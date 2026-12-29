//
//  ResetConnectionsTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import XCTest

@testable import PubNubSDK

final class ResetConnectionsTests: XCTestCase {
  // MARK: - HTTPSession

  func test_RequestInFlight_WithRetryPolicy_IsRetriedWithoutDelay() {
    let sentExpect = XCTestExpectation(description: "First attempt sent")
    let responseExpect = XCTestExpectation(description: "Response received")
    let server = MockServer { attempt, _ in
      if attempt == 1 {
        sentExpect.fulfill()
        return .silence
      }
      return .response(200, timeBody)
    }
    let session = HTTPSession(configuration: server.configuration)

    requestTime(from: server, on: session, retriedBy: slowRetry) { result in
      switch result {
      case let .success(response):
        XCTAssertEqual(response.payload.timetoken, 15_643_405_135_132_358)
      case let .failure(error):
        XCTFail("Unexpected error: \(error)")
      }
      responseExpect.fulfill()
    }
    wait(for: [sentExpect], timeout: 2.0)
    session.resetConnections()

    wait(for: [responseExpect], timeout: 2.0)
    XCTAssertEqual(server.paths, ["/time/0", "/time/0"])
  }

  func test_RequestInFlight_WithoutRetryPolicy_FailsWithConnectionLost() {
    let sentExpect = XCTestExpectation(description: "Request sent")
    let responseExpect = XCTestExpectation(description: "Request failed")
    responseExpect.assertForOverFulfill = true
    let server = MockServer { _, _ in
      sentExpect.fulfill()
      return .silence
    }
    let session = HTTPSession(configuration: server.configuration)

    requestTime(from: server, on: session, retriedBy: nil) { result in
      switch result {
      case let .success(response):
        XCTFail("Unexpected response: \(response)")
      case let .failure(error):
        XCTAssertEqual(error.pubNubError?.reason, .connectionLost)
      }
      responseExpect.fulfill()
    }
    wait(for: [sentExpect], timeout: 2.0)
    session.resetConnections()

    wait(for: [responseExpect], timeout: 2.0)
    XCTAssertEqual(server.paths, ["/time/0"])
  }

  func test_RequestCancelledBeforeReset_FailsOnceWithItsCancellation() {
    let sentExpect = XCTestExpectation(description: "Request sent")
    let responseExpect = XCTestExpectation(description: "Request failed")
    responseExpect.assertForOverFulfill = true
    let resume = DispatchSemaphore(value: 0)
    let server = MockServer { _, _ in
      sentExpect.fulfill()
      return .silence
    }
    let session = HTTPSession(configuration: server.configuration)
    let request = session.request(
      with: TimeRouter(.time, configuration: server.pubNubConfiguration(automaticRetry: nil))
    )

    request.validate().response(on: .main, decoder: TimeResponseDecoder()) { result in
      switch result {
      case let .success(response):
        XCTFail("Unexpected response: \(response)")
      case let .failure(error):
        XCTAssertEqual(error.pubNubError?.reason, .longPollingRestart)
      }
      responseExpect.fulfill()
    }
    wait(for: [sentExpect], timeout: 2.0)
    // The reset runs between the cancellation and the session's handling of it
    session.sessionQueue.async { resume.wait() }
    session.resetConnections()
    request.cancel(PubNubError(.longPollingRestart))
    resume.signal()

    wait(for: [responseExpect], timeout: 2.0)
    // Lets a second completion arrive
    session.sessionQueue.sync {}
    let settledExpect = XCTestExpectation(description: "Main queue drained")
    DispatchQueue.main.async { settledExpect.fulfill() }
    wait(for: [settledExpect], timeout: 2.0)
  }

  func test_RetryWaitingAfterNetworkError_IsMadeAtOnce() {
    let waitingExpect = XCTestExpectation(description: "Retry scheduled")
    let responseExpect = XCTestExpectation(description: "Response received")
    let server = MockServer { attempt, _ in
      attempt == 1 ? .failure(.cannotConnectToHost) : .response(200, timeBody)
    }
    let session = HTTPSession(configuration: server.configuration)
    let retry = ExpectorRetryOperator(waitingExpect, delay: 60, on: session.sessionQueue)

    requestTime(from: server, on: session, retriedBy: retry) { result in
      switch result {
      case let .success(response):
        XCTAssertEqual(response.payload.timetoken, 15_643_405_135_132_358)
      case let .failure(error):
        XCTFail("Unexpected error: \(error)")
      }
      responseExpect.fulfill()
    }
    wait(for: [waitingExpect], timeout: 2.0)
    session.resetConnections()

    wait(for: [responseExpect], timeout: 2.0)
  }

  func test_RetryBeingDecided_WhenConnectionsAreReset_IsMadeAtOnce() {
    let responseExpect = XCTestExpectation(description: "Response received")
    let server = MockServer { attempt, _ in
      attempt == 1 ? .failure(.networkConnectionLost) : .response(200, timeBody)
    }
    let session = HTTPSession(configuration: server.configuration)
    let retry = StubRetryOperator { completion in
      session.resetConnections()
      completion(.success(60))
    }

    requestTime(from: server, on: session, retriedBy: retry) { result in
      switch result {
      case let .success(response):
        XCTAssertEqual(response.payload.timetoken, 15_643_405_135_132_358)
      case let .failure(error):
        XCTFail("Unexpected error: \(error)")
      }
      responseExpect.fulfill()
    }

    wait(for: [responseExpect], timeout: 2.0)
  }

  func test_RetryDecidedButNotScheduled_WhenConnectionsAreReset_IsMadeAtOnce() {
    let responseExpect = XCTestExpectation(description: "Response received")
    let server = MockServer { attempt, _ in
      attempt == 1 ? .failure(.networkConnectionLost) : .response(200, timeBody)
    }
    let session = HTTPSession(configuration: server.configuration)
    let retry = StubRetryOperator { completion in
      completion(.success(60))
      // Runs after the session has handled the decision, and before it schedules the retry
      session.resetConnections()
    }

    requestTime(from: server, on: session, retriedBy: retry) { result in
      switch result {
      case let .success(response):
        XCTAssertEqual(response.payload.timetoken, 15_643_405_135_132_358)
      case let .failure(error):
        XCTFail("Unexpected error: \(error)")
      }
      responseExpect.fulfill()
    }

    wait(for: [responseExpect], timeout: 2.0)
  }

  func test_RetryWaitingAfterResponse_KeepsWaiting() {
    let waitingExpect = XCTestExpectation(description: "Retry scheduled")
    let retriedExpect = XCTestExpectation(description: "Not retried")
    retriedExpect.isInverted = true
    let server = MockServer { attempt, _ in
      if attempt > 1 { retriedExpect.fulfill() }
      return .response(429, Data("{}".utf8))
    }
    let session = HTTPSession(configuration: server.configuration)
    let retry = ExpectorRetryOperator(waitingExpect, delay: 60, on: session.sessionQueue)

    requestTime(from: server, on: session, retriedBy: retry) { _ in }
    wait(for: [waitingExpect], timeout: 2.0)
    session.resetConnections()

    wait(for: [retriedExpect], timeout: 0.5)
  }

  func test_AbandonedSession_WhenInvalidated_LeavesItsReplacementUsable() {
    let server = MockServer { _, _ in .response(200, timeBody) }
    let session = HTTPSession(configuration: server.configuration)
    let abandoned = session.session as? URLSession
    let responseExpect = XCTestExpectation(description: "Response received")

    session.resetConnections()
    session.sessionQueue.sync {
      if let abandoned = abandoned {
        session.delegate?.urlSession(abandoned, didBecomeInvalidWithError: nil)
      }
    }
    requestTime(from: server, on: session, retriedBy: nil) { result in
      switch result {
      case let .success(response):
        XCTAssertEqual(response.payload.timetoken, 15_643_405_135_132_358)
      case let .failure(error):
        XCTFail("Unexpected error: \(error)")
      }
      responseExpect.fulfill()
    }

    wait(for: [responseExpect], timeout: 2.0)
  }

  func test_AbandonedTask_WhenItEnds_IsNotLoggedAsOrphaned() throws {
    let sentExpect = XCTestExpectation(description: "Request sent")
    let logWriter = MockLogWriter()
    let server = MockServer { _, _ in
      sentExpect.fulfill()
      return .silence
    }
    let session = HTTPSession(configuration: server.configuration)
      .usingDefault(logger: PubNubLogger(levels: [.warn], writers: [logWriter]))
    let abandoned = try XCTUnwrap(session.session as? URLSession)
    let request = session.request(
      with: TimeRouter(.time, configuration: server.pubNubConfiguration(automaticRetry: nil))
    )
    wait(for: [sentExpect], timeout: 2.0)
    let task = try XCTUnwrap((request as? Request)?.task)

    session.resetConnections()
    session.sessionQueue.sync {
      session.delegate?.urlSession(abandoned, task: task, didCompleteWithError: URLError(.cancelled))
    }

    XCTAssertEqual(logWriter.messageCount, 0)
  }

  func test_InvalidatedSession_IsNotReplaced() {
    let session = HTTPSession(configuration: .ephemeral)
    let original = session.session as? URLSession
    session.invalidateAndCancel()

    session.resetConnections()

    session.sessionQueue.sync {
      XCTAssertTrue(original === session.session as? URLSession)
    }
  }

  func test_SessionInvalidatedDuringReset_InvalidatesTheReplacementToo() throws {
    let sessionQueue = DispatchQueue(label: "reset-connections-tests.session")
    let delegate = HTTPSessionDelegate()
    let original = MockReplaceableSession(
      configuration: .ephemeral,
      delegate: delegate,
      delegateQueue: OperationQueue(maxConcurrentOperationCount: 1, underlyingQueue: sessionQueue)
    )
    let session = HTTPSession(
      session: original,
      delegate: delegate,
      logger: PubNubLogger.defaultLogger(),
      sessionQueue: sessionQueue
    )
    let replacement = Atomic<MockReplaceableSession?>(nil)
    original.onReplaced = { newSession in
      replacement.lockedWrite { $0 = newSession }
      session.invalidateAndCancel()
    }

    session.resetConnections()
    sessionQueue.sync {}

    XCTAssertTrue(original.isInvalidated)
    XCTAssertTrue(try XCTUnwrap(replacement.lockedRead { $0 }).isInvalidated)
  }

  // MARK: - PubNub

  func test_ResetConnections_ResetsTheRESTSubscribeAndPresenceSessions() {
    let restSession = MockSession()
    let subscribeSession = MockSession()
    let presenceSession = MockSession()
    let container = DependencyContainer(configuration: TestPubNubFactory.makeConfig())
    container.register(value: restSession, forKey: DefaultHTTPSessionDependencyKey.self)
    container.register(value: subscribeSession, forKey: HTTPSubscribeSessionDependencyKey.self)
    container.register(value: presenceSession, forKey: HTTPPresenceSessionDependencyKey.self)
    let client = PubNub(container: container)

    client.resetConnections()

    XCTAssertEqual(restSession.resetCount, 1)
    XCTAssertEqual(subscribeSession.resetCount, 1)
    XCTAssertEqual(presenceSession.resetCount, 1)
  }

  func test_Subscription_WhenConnectionsAreReset_ContinuesFromItsTimetoken() {
    let pollExpect = XCTestExpectation(description: "Long poll sent")
    let messageExpect = XCTestExpectation(description: "Message received")
    let server = MockServer { attempt, _ in
      switch attempt {
      case 1:
        return .response(200, handshakeBody)
      case 2:
        pollExpect.fulfill()
        return .silence
      case 3:
        return .response(200, subscribeMessageBody)
      default:
        return .silence
      }
    }
    let client = makeClient(of: server, automaticRetry: slowRetry)
    let statuses = Atomic<[ConnectionStatus]>([])
    client.onConnectionStateChange = { status in statuses.lockedWrite { $0.append(status) } }
    let subscription = client.channel("channel").subscription()
    subscription.onMessage = { message in
      XCTAssertEqual(message.payload.stringOptional, "hello")
      messageExpect.fulfill()
    }

    subscription.subscribe()
    wait(for: [pollExpect], timeout: 2.0)
    client.resetConnections()

    wait(for: [messageExpect], timeout: 2.0)
    XCTAssertEqual(Array(server.timetokens.prefix(3)), ["0", "100", "100"])
    XCTAssertFalse(server.paths.contains { $0.hasSuffix("/leave") })
    XCTAssertEqual(statuses.lockedRead { $0 }, [.connected])
  }

  func test_Subscription_WithoutRetryPolicy_WhenConnectionsAreReset_StaysConnected() {
    let pollExpect = XCTestExpectation(description: "Long poll sent")
    let messageExpect = XCTestExpectation(description: "Message received")
    let server = MockServer { attempt, _ in
      switch attempt {
      case 1:
        return .response(200, handshakeBody)
      case 2:
        pollExpect.fulfill()
        return .silence
      case 3:
        return .response(200, subscribeMessageBody)
      default:
        return .silence
      }
    }
    let client = makeClient(of: server, automaticRetry: nil)
    let statuses = Atomic<[ConnectionStatus]>([])
    client.onConnectionStateChange = { status in statuses.lockedWrite { $0.append(status) } }
    let subscription = client.channel("channel").subscription()
    subscription.onMessage = { message in
      XCTAssertEqual(message.payload.stringOptional, "hello")
      messageExpect.fulfill()
    }

    subscription.subscribe()
    wait(for: [pollExpect], timeout: 2.0)
    client.resetConnections()

    wait(for: [messageExpect], timeout: 2.0)
    XCTAssertEqual(statuses.lockedRead { $0 }, [.connected])
  }

  func test_LegacySubscription_WhenConnectionsAreReset_ContinuesFromItsTimetoken() {
    let pollExpect = XCTestExpectation(description: "Long poll sent")
    let messageExpect = XCTestExpectation(description: "Message received")
    let server = MockServer { attempt, _ in
      switch attempt {
      case 1:
        return .response(200, handshakeBody)
      case 2:
        pollExpect.fulfill()
        return .silence
      case 3:
        return .response(200, subscribeMessageBody)
      default:
        return .silence
      }
    }
    let client = makeClient(of: server, automaticRetry: nil, enableEventEngine: false)
    let subscription = client.channel("channel").subscription()
    subscription.onMessage = { message in
      XCTAssertEqual(message.payload.stringOptional, "hello")
      messageExpect.fulfill()
    }

    subscription.subscribe()
    wait(for: [pollExpect], timeout: 2.0)
    client.resetConnections()

    wait(for: [messageExpect], timeout: 2.0)
    // The first request of a legacy subscription has no timetoken
    XCTAssertEqual(Array(server.timetokens.prefix(2)), ["100", "100"])
    XCTAssertEqual(client.connectionStatus, .connected)
  }

  func test_Subscription_WhenConnectionsAreResetMoreOftenThanItsRetryLimit_StaysConnected() {
    let firstPollExpect = XCTestExpectation(description: "Long poll sent")
    let secondPollExpect = XCTestExpectation(description: "Long poll sent again")
    let messageExpect = XCTestExpectation(description: "Message received")
    let server = MockServer { attempt, _ in
      switch attempt {
      case 1:
        return .response(200, handshakeBody)
      case 2:
        firstPollExpect.fulfill()
        return .silence
      case 3:
        secondPollExpect.fulfill()
        return .silence
      case 4:
        return .response(200, subscribeMessageBody)
      default:
        return .silence
      }
    }
    let client = makeClient(of: server, automaticRetry: AutomaticRetry(retryLimit: 1, policy: .linear(delay: 60)))
    let statuses = Atomic<[ConnectionStatus]>([])
    client.onConnectionStateChange = { status in statuses.lockedWrite { $0.append(status) } }
    let subscription = client.channel("channel").subscription()
    subscription.onMessage = { message in
      XCTAssertEqual(message.payload.stringOptional, "hello")
      messageExpect.fulfill()
    }

    subscription.subscribe()
    wait(for: [firstPollExpect], timeout: 2.0)
    client.resetConnections()
    wait(for: [secondPollExpect], timeout: 2.0)
    client.resetConnections()

    wait(for: [messageExpect], timeout: 2.0)
    XCTAssertEqual(statuses.lockedRead { $0 }, [.connected])
  }

  func test_Subscription_WhenConnectionsAreResetDuringResponse_ReceivesTheWholeResponseAgain() {
    let partExpect = XCTestExpectation(description: "Part of the response received")
    let messageExpect = XCTestExpectation(description: "Message received")
    let server = MockServer { attempt, _ in
      switch attempt {
      case 1:
        return .response(200, handshakeBody)
      case 2:
        return .unfinishedResponse(200, Data(subscribeMessageBody.prefix(40)))
      case 3:
        return .response(200, subscribeMessageBody)
      default:
        return .silence
      }
    }
    let stream = SessionListener(queue: DispatchQueue(label: "reset-connections-tests.stream"))
    stream.sessionTaskDidReceiveData = { _, _, data in
      if data.count == 40 { partExpect.fulfill() }
    }
    let client = makeClient(of: server, automaticRetry: slowRetry, subscribeStream: stream)
    let statuses = Atomic<[ConnectionStatus]>([])
    client.onConnectionStateChange = { status in statuses.lockedWrite { $0.append(status) } }
    let subscription = client.channel("channel").subscription()
    subscription.onMessage = { message in
      XCTAssertEqual(message.payload.stringOptional, "hello")
      messageExpect.fulfill()
    }

    subscription.subscribe()
    wait(for: [partExpect], timeout: 2.0)
    client.resetConnections()

    wait(for: [messageExpect], timeout: 2.0)
    XCTAssertEqual(statuses.lockedRead { $0 }, [.connected])
  }

  func test_HeartbeatInFlight_WithPresenceExcludedFromRetries_IsSentAgain() {
    let sentExpect = XCTestExpectation(description: "Heartbeat sent")
    let responseExpect = XCTestExpectation(description: "Heartbeat answered")
    let server = MockServer { attempt, _ in
      if attempt == 1 {
        sentExpect.fulfill()
        return .silence
      }
      return .response(200, Data(#"{"status":200,"message":"OK","service":"Presence"}"#.utf8))
    }
    let session = HTTPSession(configuration: server.configuration)
    let heartbeat = PresenceHeartbeatRequest(
      channels: ["channel"],
      groups: [],
      channelStates: [:],
      configuration: server.pubNubConfiguration(automaticRetry: .default),
      session: session,
      sessionResponseQueue: .main
    )

    heartbeat.execute { result in
      if case let .failure(error) = result {
        XCTFail("Unexpected error: \(error)")
      }
      responseExpect.fulfill()
    }
    wait(for: [sentExpect], timeout: 2.0)
    session.resetConnections()

    wait(for: [responseExpect], timeout: 2.0)
    XCTAssertEqual(server.paths.count, 2)
  }
}

// MARK: - Fixtures

private let timeBody = Data("[15643405135132358]".utf8)

private let handshakeBody = Data(#"{"t":{"t":"100","r":1},"m":[]}"#.utf8)

private let subscribeMessageBody = Data(
  #"{"t":{"t":"200","r":1},"m":[{"a":"1","f":0,"p":{"t":"150","r":1},"k":"sub-key","c":"channel","d":"hello"}]}"#.utf8
)

/// A policy whose delay no test waits for
private let slowRetry = AutomaticRetry(retryLimit: 3, policy: .linear(delay: 60))

private func makeClient(
  of server: MockServer,
  automaticRetry: AutomaticRetry?,
  subscribeStream: SessionStream? = nil,
  enableEventEngine: Bool = true
) -> PubNub {
  PubNub(
    configuration: server.pubNubConfiguration(automaticRetry: automaticRetry, enableEventEngine: enableEventEngine),
    session: HTTPSession(configuration: server.configuration),
    subscribeSession: HTTPSession(configuration: server.configuration, sessionStream: subscribeStream)
  )
}

private func requestTime(
  from server: MockServer,
  on session: HTTPSession,
  retriedBy requestOperator: RequestOperator?,
  completion: @escaping (Result<EndpointResponse<TimeResponseDecoder.Payload>, Error>) -> Void
) {
  session.route(
    TimeRouter(.time, configuration: server.pubNubConfiguration(automaticRetry: nil)),
    requestOperator: requestOperator,
    responseDecoder: TimeResponseDecoder(),
    completion: completion
  )
}

/// Retries after `delay`, and fulfills its expectation once the session has scheduled the retry
private struct ExpectorRetryOperator: RequestOperator {
  private let expectation: XCTestExpectation
  private let delay: TimeInterval
  private let sessionQueue: DispatchQueue

  init(_ expectation: XCTestExpectation, delay: TimeInterval, on sessionQueue: DispatchQueue) {
    self.expectation = expectation
    self.delay = delay
    self.sessionQueue = sessionQueue
  }

  func retry(
    _: RequestReplaceable,
    for _: SessionReplaceable,
    dueTo _: Error,
    completion: @escaping (Result<TimeInterval, Error>) -> Void
  ) {
    completion(.success(delay))
    // The session handles the result in one block on its serial queue and schedules the retry in a second one
    sessionQueue.async {
      sessionQueue.async { expectation.fulfill() }
    }
  }
}

/// Decides each retry with its closure
private struct StubRetryOperator: RequestOperator {
  let decide: (_ completion: @escaping (Result<TimeInterval, Error>) -> Void) -> Void

  func retry(
    _: RequestReplaceable,
    for _: SessionReplaceable,
    dueTo _: Error,
    completion: @escaping (Result<TimeInterval, Error>) -> Void
  ) {
    decide(completion)
  }
}

/// Records whether it has been invalidated, and reports the session that `HTTPSession` makes to replace it
private final class MockReplaceableSession: MockURLSession {
  var onReplaced: ((MockReplaceableSession) -> Void)?
  private let invalidated = Atomic(false)

  var isInvalidated: Bool {
    invalidated.lockedRead { $0 }
  }

  required init(configuration: URLSessionConfiguration, delegate: URLSessionDelegate?, delegateQueue: OperationQueue?) {
    super.init(configuration: configuration, delegate: delegate, delegateQueue: delegateQueue)

    let replaced = (delegate as? HTTPSessionDelegate)?.sessionBridge as? HTTPSession
    (replaced?.session as? MockReplaceableSession)?.onReplaced?(self)
  }

  override func invalidateAndCancel() {
    invalidated.lockedWrite { $0 = true }
    super.invalidateAndCancel()
  }
}

/// Counts how often its connections are reset. Nothing is sent
private final class MockSession: SessionReplaceable {
  let sessionID = UUID()
  let session: URLSessionReplaceable = URLSession(configuration: .ephemeral)
  let sessionQueue = DispatchQueue(label: "reset-connections-tests.mock-session")
  var defaultRequestOperator: RequestOperator?
  var sessionStream: SessionStream?
  var logger = PubNubLogger.defaultLogger()
  private(set) var resetCount = 0

  func resetConnections() {
    resetCount += 1
  }

  func request(with router: HTTPRouter, requestOperator: RequestOperator?) -> RequestReplaceable {
    Request(
      with: router,
      requestQueue: sessionQueue,
      sessionStream: nil,
      requestOperator: requestOperator,
      delegate: HTTPSession(configuration: .ephemeral),
      createdBy: sessionID,
      logger: logger
    )
  }
}

/// Counts the messages it is sent
private final class MockLogWriter: LogWriter {
  let executor: LogExecutable = LogExecutionType.none
  let prefix: LogPrefix = [.all]
  private let messages = AtomicInt(0)

  var messageCount: Int32 {
    messages.get()
  }

  func send(message _: @autoclosure @escaping () -> LogMessage, metadata _: LogMetadata) {
    messages.increment()
  }
}

/// Answers the requests of the sessions made with its `configuration`, without a network
private final class MockServer {
  enum Reply {
    case response(Int, Data)
    /// Sends this much of a response and never the rest
    case unfinishedResponse(Int, Data)
    case failure(URLError.Code)
    /// Never answers, as a connection that has died without an error
    case silence
  }

  let origin = "\(UUID().uuidString.lowercased()).test"
  private let reply: (_ attempt: Int, URLRequest) -> Reply
  private let requests = Atomic<[URLRequest]>([])

  init(reply: @escaping (_ attempt: Int, URLRequest) -> Reply) {
    self.reply = reply
    MockServerProtocol.servers.lockedWrite { $0[origin] = self }
  }

  var configuration: URLSessionConfiguration {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [MockServerProtocol.self]
    return configuration
  }

  var paths: [String] {
    requests.lockedRead { $0.compactMap { $0.url?.path } }
  }

  var timetokens: [String] {
    requests.lockedRead {
      $0.compactMap { request in
        request.url
          .flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?
          .queryItems?.first { $0.name == "tt" }?.value
      }
    }
  }

  func pubNubConfiguration(automaticRetry: AutomaticRetry?, enableEventEngine: Bool = true) -> PubNubConfiguration {
    PubNubConfiguration(
      publishKey: "pub-key",
      subscribeKey: "sub-key",
      userId: "user",
      origin: origin,
      automaticRetry: automaticRetry,
      enableEventEngine: enableEventEngine
    )
  }

  func receive(_ request: URLRequest) -> Reply {
    let attempt = requests.lockedWrite { requests -> Int in
      requests.append(request)
      return requests.count
    }
    return reply(attempt, request)
  }
}

private final class MockServerProtocol: URLProtocol {
  static let servers = Atomic<[String: MockServer]>([:])

  override static func canInit(with _: URLRequest) -> Bool {
    true
  }

  override static func canonicalRequest(for request: URLRequest) -> URLRequest {
    request
  }

  override func startLoading() {
    guard let url = request.url, let server = Self.servers.lockedRead({ $0[url.host ?? ""] }) else {
      client?.urlProtocol(self, didFailWithError: URLError(.cannotFindHost))
      return
    }

    switch server.receive(request) {
    case let .response(status, body):
      send(status, body, from: url)
      client?.urlProtocolDidFinishLoading(self)
    case let .unfinishedResponse(status, body):
      send(status, body, from: url)
    case let .failure(code):
      client?.urlProtocol(self, didFailWithError: URLError(code))
    case .silence:
      break
    }
  }

  override func stopLoading() {}

  private func send(_ status: Int, _ body: Data, from url: URL) {
    // With a content type, `URLSession` does not hold back the start of the body to guess one
    let headers = ["Content-Type": "application/json"]
    if let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: headers) {
      client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    }
    client?.urlProtocol(self, didLoad: body)
  }
}

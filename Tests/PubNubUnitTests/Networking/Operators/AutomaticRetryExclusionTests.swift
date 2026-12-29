//
//  AutomaticRetryExclusionTests.swift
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

final class AutomaticRetryExclusionTests: XCTestCase {
  // MARK: - Built-in session

  func test_BuiltInSession_WithLostConnection_LeavesRetryingToTheRequest() throws {
    let retryExpect = XCTestExpectation(description: "Retry declined")
    retryExpect.assertForOverFulfill = true
    let client = PubNub(configuration: makeConfiguration(excluded: [.messageSend]))
    let sessionOperator = try XCTUnwrap(client.networkSession.defaultRequestOperator)
    let request = makeUnsentRequest()

    sessionOperator.retry(request, for: client.networkSession, dueTo: URLError(.networkConnectionLost)) { result in
      switch result {
      case let .success(delay):
        XCTFail("Unexpected retry after \(delay) s")
      case let .failure(error):
        XCTAssertEqual(error.urlError?.code, .networkConnectionLost)
      }
      retryExpect.fulfill()
    }

    wait(for: [retryExpect], timeout: 1.0)
  }

  func test_Publish_WithLostConnectionAndMessageSendExcluded_IsSentOnce() throws {
    let publishExpect = XCTestExpectation(description: "Publish failed")
    publishExpect.assertForOverFulfill = true
    let configuration = makeConfiguration(excluded: [.messageSend])
    let sessions = try MockURLSession.mockSession(for: [])
    sessions.mockSession.responseForDataTask = { task, _ in
      task.mockError = URLError(.networkConnectionLost)
      return task
    }
    let client = PubNub(
      configuration: configuration,
      session: try makeBuiltInSession(from: sessions.session, configuration: configuration)
    )

    client.publish(channel: "channel", message: "message") { result in
      switch result {
      case let .success(timetoken):
        XCTFail("Unexpected publish at \(timetoken)")
      case let .failure(error):
        XCTAssertEqual(error.pubNubError?.reason, .connectionLost)
        XCTAssertEqual(sessions.mockSession.tasks.count, 1)
      }
      publishExpect.fulfill()
    }

    wait(for: [publishExpect], timeout: 1.0)
  }

  func test_Publish_WithMessageSendExcluded_HasNoRetryOperator() {
    let session = MockSession()
    let client = PubNub(configuration: makeConfiguration(excluded: [.messageSend]), session: session)

    client.publish(channel: "channel", message: "message") { _ in }

    XCTAssertEqual(session.retryOperators, [nil])
  }

  // MARK: - App Context

  func test_AppContextRequest_WithAppContextExcluded_HasNoRetryOperator() {
    let session = MockSession()
    let client = PubNub(configuration: makeConfiguration(excluded: [.appContext]), session: session)

    client.allUserMetadata { _ in }

    XCTAssertEqual(session.retryOperators, [nil])
  }

  func test_AppContextRequest_WithAppContextNotExcluded_HasRetryOperator() {
    let session = MockSession()
    let client = PubNub(configuration: makeConfiguration(excluded: []), session: session)

    client.allUserMetadata { _ in }

    XCTAssertEqual(session.retryOperators, [AutomaticRetry(excluded: [])])
  }

  // MARK: - Legacy presence

  func test_LegacyPresenceLeave_WithPresenceExcluded_HasNoRetryOperator() {
    let session = MockSession()
    let strategy = LegacySubscriptionSessionStrategy(
      configuration: makeConfiguration(excluded: [.presence]),
      network: session,
      presenceSession: MockSession()
    )

    strategy.presenceLeave(for: "user", on: ["channel"], and: []) { _ in }

    XCTAssertEqual(session.retryOperators, [nil])
  }

  func test_LegacyPresenceLeave_WithPresenceNotExcluded_HasRetryOperator() {
    let session = MockSession()
    let strategy = LegacySubscriptionSessionStrategy(
      configuration: makeConfiguration(excluded: []),
      network: session,
      presenceSession: MockSession()
    )

    strategy.presenceLeave(for: "user", on: ["channel"], and: []) { _ in }

    XCTAssertEqual(session.retryOperators, [AutomaticRetry(excluded: [])])
  }

  // MARK: - Requests that no endpoint group covers

  func test_TimeRequest_WithEveryEndpointExcluded_HasRetryOperator() {
    let session = MockSession()
    let client = PubNub(configuration: makeConfiguration(excluded: allEndpoints), session: session)

    client.time { _ in }

    XCTAssertEqual(session.retryOperators, [AutomaticRetry(excluded: allEndpoints)])
  }

  func test_DataSyncRequest_WithEveryEndpointExcluded_HasRetryOperator() {
    let session = MockSession()
    let client = PubNub(configuration: makeConfiguration(excluded: allEndpoints), session: session)

    client.dataSync.getEntity(id: "entity") { _ in }

    XCTAssertEqual(session.retryOperators, [AutomaticRetry(excluded: allEndpoints)])
  }

  func test_TimeRequest_WithoutAutomaticRetry_HasNoRetryOperator() {
    let session = MockSession()
    let client = PubNub(
      configuration: PubNubConfiguration(
        publishKey: "pub-key", subscribeKey: "sub-key", userId: "user", automaticRetry: nil
      ),
      session: session
    )

    client.time { _ in }

    XCTAssertEqual(session.retryOperators, [nil])
  }
}

// MARK: - Fixtures

private extension AutomaticRetryExclusionTests {
  var allEndpoints: [AutomaticRetry.Endpoint] {
    AutomaticRetry.defaultExcludedEndpoints + [.subscribe]
  }

  func makeConfiguration(excluded: [AutomaticRetry.Endpoint]) -> PubNubConfiguration {
    PubNubConfiguration(
      publishKey: "pub-key",
      subscribeKey: "sub-key",
      userId: "user",
      automaticRetry: AutomaticRetry(excluded: excluded)
    )
  }

  /// Sets up a mocked session as the SDK sets up the one it creates when the caller supplies none
  func makeBuiltInSession(
    from session: HTTPSession?,
    configuration: PubNubConfiguration
  ) throws -> SessionReplaceable {
    let session = try XCTUnwrap(session)
    DefaultHTTPSessionDependencyKey.onValueResolved(
      value: session,
      in: DependencyContainer(configuration: configuration)
    )
    return session
  }
}

private func makeUnsentRequest() -> Request {
  Request(
    with: TimeRouter(.time, configuration: TestPubNubFactory.makeConfig()),
    requestQueue: DispatchQueue(label: "AutomaticRetryExclusionTests"),
    sessionStream: nil,
    requestOperator: nil,
    delegate: HTTPSession(configuration: .ephemeral),
    createdBy: UUID(),
    logger: PubNubLogger.defaultLogger()
  )
}

/// Records the retry policy each request is made with. Nothing is sent
private final class MockSession: SessionReplaceable {
  let sessionID = UUID()
  let session: URLSessionReplaceable = URLSession(configuration: .ephemeral)
  let sessionQueue = DispatchQueue(label: "MockSession")
  var defaultRequestOperator: RequestOperator?
  var sessionStream: SessionStream?
  var logger = PubNubLogger.defaultLogger()
  private(set) var retryOperators: [AutomaticRetry?] = []

  func request(with _: HTTPRouter, requestOperator: RequestOperator?) -> RequestReplaceable {
    retryOperators.append(requestOperator as? AutomaticRetry)
    return makeUnsentRequest()
  }

  func route<Decoder>(
    _: HTTPRouter,
    requestOperator: RequestOperator?,
    responseDecoder _: Decoder,
    responseQueue _: DispatchQueue,
    completion _: @escaping (Result<EndpointResponse<Decoder.Payload>, Error>) -> Void
  ) where Decoder: ResponseDecoder {
    retryOperators.append(requestOperator as? AutomaticRetry)
  }
}

//
//  AutomaticRetryTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import XCTest
@testable import PubNubSDK

class AutomaticRetryTests: XCTestCase {
  let defaultLinearPolicy = AutomaticRetry.ReconnectionPolicy.defaultLinear
  let defaultExpoentialPolicy = AutomaticRetry.ReconnectionPolicy.defaultExponential

  func test_ReconnectionPolicy_DefaultLinear_HasDelayOfThree() {
    switch defaultLinearPolicy {
    case let .linear(delay):
      XCTAssertEqual(delay, 3)
    default:
      XCTFail("Default Linear Policy should only match to linear case")
    }
  }

  func test_ReconnectionPolicy_DefaultExponential_HasMinTwoMaxOneHundredFifty() {
    switch defaultExpoentialPolicy {
    case let .exponential(minDelay, maxDelay):
      XCTAssertEqual(minDelay, 2)
      XCTAssertEqual(maxDelay, 150)
    default:
      XCTFail("Default Exponential Policy should only match to linear case")
    }
  }

  // MARK: - init() & Equatable

  func test_DefaultInit_MatchesDefaultPolicy() {
    let testPolicy = AutomaticRetry.default
    let policy = AutomaticRetry()

    XCTAssertEqual(testPolicy, policy)
  }

  func test_Default_HasRetryLimitOfSix() {
    XCTAssertEqual(AutomaticRetry.default.retryLimit, 6)
  }

  func test_None_HasRetryLimitOfZeroWithoutWarnings() {
    let policy = AutomaticRetry.none

    XCTAssertEqual(policy.retryLimit, 0)
    XCTAssertEqual(policy.validationWarnings, [])
  }

  func test_InitWithRetryLimitOfZero_RaisesLimitToOneWithWarning() {
    let policy = AutomaticRetry(retryLimit: 0)

    XCTAssertEqual(policy.retryLimit, 1)
    XCTAssertEqual(policy.validationWarnings, ["retryLimit must be at least 1, using 1"])
  }

  func test_InitWithInvalidLinearDelay_ClampsToMinimumDelay() {
    let invalidBasePolicy = AutomaticRetry.ReconnectionPolicy.linear(delay: -1.0)
    let validBasePolicy = AutomaticRetry.ReconnectionPolicy.linear(delay: 2.0)

    let testPolicy = AutomaticRetry(
      retryLimit: 2,
      policy: invalidBasePolicy,
      retryableHTTPStatusCodes: [],
      retryableURLErrorCodes: []
    )

    XCTAssertNotEqual(testPolicy.policy, invalidBasePolicy)
    XCTAssertEqual(testPolicy.policy, validBasePolicy)
  }

  func test_InitWithValidLinearDelay_PreservesPolicy() {
    let validLinearPolicy = AutomaticRetry
      .ReconnectionPolicy
      .linear(delay: 2.0)

    let testPolicy = AutomaticRetry(
      retryLimit: 2,
      policy: validLinearPolicy,
      retryableHTTPStatusCodes: [],
      retryableURLErrorCodes: []
    )

    XCTAssertEqual(testPolicy.policy, validLinearPolicy)
  }

  // MARK: shouldRetry(response:error:)

  func test_ResponseMatchesRetryableStatusCode_ReturnsTrue() throws {
    let url = try XCTUnwrap(URL(string: "http://example.com"))
    let testStatusCode = 500

    let testPolicy = AutomaticRetry(
      retryLimit: 2,
      policy: .linear(delay: 2.0),
      retryableHTTPStatusCodes: [testStatusCode],
      retryableURLErrorCodes: []
    )
    let testResponse = HTTPURLResponse(
      url: url,
      statusCode: testStatusCode,
      httpVersion: nil,
      headerFields: [:]
    )

    XCTAssertTrue(testPolicy.shouldRetry(response: testResponse, error: PubNubError(.unknown)))
  }

  func test_ResponseIsTooManyRequests_ReturnsTrue() throws {
    let url = try XCTUnwrap(URL(string: "http://example.com"))
    let testStatusCode = 429

    let testPolicy = AutomaticRetry(
      retryLimit: 2,
      policy: .linear(delay: 2.0)
    )
    let testResponse = HTTPURLResponse(
      url: url,
      statusCode: testStatusCode,
      httpVersion: nil,
      headerFields: [:]
    )

    XCTAssertTrue(testPolicy.shouldRetry(response: testResponse, error: PubNubError(.unknown)))
  }

  func test_ErrorMatchesRetryableURLErrorCode_ReturnsTrue() {
    let testURLErrorCode = URLError.Code.timedOut
    let testError = URLError(testURLErrorCode)

    let testPolicy = AutomaticRetry(
      retryLimit: 2,
      policy: .linear(delay: 2.0),
      retryableHTTPStatusCodes: [],
      retryableURLErrorCodes: [testURLErrorCode]
    )

    XCTAssertTrue(testPolicy.shouldRetry(response: nil, error: testError))
  }

  func test_ErrorNotInRetryableCodes_ReturnsFalse() {
    let testError = URLError(.timedOut)
    let testPolicy = AutomaticRetry(
      retryLimit: 2,
      policy: .linear(delay: 2.0),
      retryableHTTPStatusCodes: [],
      retryableURLErrorCodes: []
    )

    XCTAssertFalse(testPolicy.shouldRetry(response: nil, error: testError))
  }

  // MARK: - exponentialBackoff(minDelay:maxDelay)

  func test_ReconnectionPolicy_ExponentialBackoff_ReturnsExpectedDelays() {
    let maxRetryCount = 5
    let maxDelay = UInt.max
    let delayForRetry = [2.0...3.0, 4.0...5.0, 8.0...9.0, 16.0...17.0, 32.0...33.0]

    for count in 0..<maxRetryCount {
      let policy = AutomaticRetry.ReconnectionPolicy.exponential(minDelay: UInt(2.0), maxDelay: maxDelay)
      let delay = policy.delay(for: count)

      XCTAssertTrue(delayForRetry[count].contains(delay))
    }
  }

  func test_ReconnectionPolicy_ExponentialBackoffExceedsMax_CapsAtMaxDelay() {
    let maxRetryCount = 5
    let maxDelay = 15
    let delayForRetry = [2.0...3.0, 4.0...5.0, 8.0...9.0, 15.0...16.0, 15.0...16.0]

    for count in 0..<maxRetryCount {
      let policy = AutomaticRetry.ReconnectionPolicy.exponential(minDelay: UInt(2.0), maxDelay: UInt(maxDelay))
      let delay = policy.delay(for: count)

      XCTAssertTrue(delayForRetry[count].contains(delay))
    }
  }

  func test_ReconnectionPolicy_ExponentialBackoffWithHighMinDelay_StartsAtMinDelay() {
    let maxRetryCount = 5
    let maxDelay = UInt.max
    let delayForRetry = [8.0...9.0, 16...17, 32.0...33.0, 64.0...65.0, 128.0...129.0]

    for count in 0..<maxRetryCount {
      let policy = AutomaticRetry.ReconnectionPolicy.exponential(minDelay: UInt(8.0), maxDelay: UInt(maxDelay))
      let delay = policy.delay(for: count)

      XCTAssertTrue(delayForRetry[count].contains(delay))
    }
  }

  // MARK: - Requests sent by a client

  func test_None_FirstSubscribeFailsWithServerError_IsSentOnce() throws {
    let statusExpect = XCTestExpectation(description: "Connection Status")
    let (client, urlSession) = try makeSubscribingClient(
      automaticRetry: .none,
      responses: ["internalServiceError_StatusCode", "internalServiceError_StatusCode"]
    )

    client.onConnectionStateChange = { status in
      XCTAssertEqual(status, .connectionError(PubNubError(.internalServiceError)))
      statusExpect.fulfill()
    }
    client.subscribe(to: ["test-channel"])

    wait(for: [statusExpect], timeout: 5.0)
    XCTAssertEqual(urlSession.tasks.count, 1)
  }

  func test_None_LongPollFailsWithServerError_IsSentOnce() throws {
    let statusExpect = XCTestExpectation(description: "Connection Statuses")
    statusExpect.expectedFulfillmentCount = 2
    let (client, urlSession) = try makeSubscribingClient(
      automaticRetry: .none,
      responses: [
        "subscription_handshake_success",
        "internalServiceError_StatusCode",
        "internalServiceError_StatusCode"
      ]
    )
    var statuses = [ConnectionStatus]()

    client.onConnectionStateChange = { status in
      statuses.append(status)
      statusExpect.fulfill()
    }
    client.subscribe(to: ["test-channel"])

    wait(for: [statusExpect], timeout: 5.0)
    XCTAssertEqual(statuses, [.connected, .disconnectedUnexpectedly(PubNubError(.internalServiceError))])
    XCTAssertEqual(urlSession.tasks.count, 2)
  }

  func test_None_LongPollLosesConnection_IsSentOnce() throws {
    let statusExpect = XCTestExpectation(description: "Connection Statuses")
    statusExpect.expectedFulfillmentCount = 2
    let (client, urlSession) = try makeSubscribingClient(
      automaticRetry: .none,
      responses: ["subscription_handshake_success", "networkConnectionLost", "networkConnectionLost"]
    )
    var statuses = [ConnectionStatus]()

    client.onConnectionStateChange = { status in
      statuses.append(status)
      statusExpect.fulfill()
    }
    client.subscribe(to: ["test-channel"])

    wait(for: [statusExpect], timeout: 5.0)
    XCTAssertEqual(statuses, [.connected, .disconnectedUnexpectedly(PubNubError(.connectionLost))])
    XCTAssertEqual(urlSession.tasks.count, 2)
  }

  func test_NoneWithoutEventEngine_LongPollFailsWithServerError_IsSentOnce() throws {
    let statusExpect = XCTestExpectation(description: "Connection Statuses")
    statusExpect.expectedFulfillmentCount = 2
    let (client, urlSession) = try makeSubscribingClient(
      automaticRetry: .none,
      enableEventEngine: false,
      responses: [
        "subscription_handshake_success",
        "internalServiceError_StatusCode",
        "internalServiceError_StatusCode"
      ]
    )
    var statuses = [ConnectionStatus]()

    client.onConnectionStateChange = { status in
      statuses.append(status)
      statusExpect.fulfill()
    }
    client.subscribe(to: ["test-channel"])

    wait(for: [statusExpect], timeout: 5.0)
    XCTAssertEqual(statuses, [.connected, .disconnectedUnexpectedly(PubNubError(.internalServiceError))])
    XCTAssertEqual(urlSession.tasks.count, 2)
  }

  // A client sets its policy only on a REST session that it makes itself, so the publish tests set it on the mock session

  func test_None_PublishFailsWithServerError_IsSentOnce() throws {
    let publishExpect = XCTestExpectation(description: "Publish Response")
    let sessions = try MockURLSession.mockSession(
      for: ["internalServiceError_StatusCode", "internalServiceError_StatusCode"],
      request: AutomaticRetry.none
    )
    let client = TestPubNubFactory.make(session: sessions.session)

    client.publish(channel: "test-channel", message: "test-message") { result in
      switch result {
      case .success:
        XCTFail("Expected the publish to fail")
      case let .failure(error):
        XCTAssertEqual(error.pubNubError?.reason, .internalServiceError)
      }
      publishExpect.fulfill()
    }

    wait(for: [publishExpect], timeout: 5.0)
    XCTAssertEqual(sessions.mockSession.tasks.count, 1)
  }

  func test_RetryLimitOfOne_PublishFailsWithServerError_IsSentTwice() throws {
    let publishExpect = XCTestExpectation(description: "Publish Response")
    let sessions = try MockURLSession.mockSession(
      for: ["internalServiceError_StatusCode", "internalServiceError_StatusCode"],
      request: AutomaticRetry(retryLimit: 1)
    )
    let client = TestPubNubFactory.make(session: sessions.session)

    client.publish(channel: "test-channel", message: "test-message") { result in
      switch result {
      case .success:
        XCTFail("Expected the publish to fail")
      case let .failure(error):
        XCTAssertEqual(error.pubNubError?.reason, .internalServiceError)
      }
      publishExpect.fulfill()
    }

    wait(for: [publishExpect], timeout: 5.0)
    XCTAssertEqual(sessions.mockSession.tasks.count, 2)
  }

  func test_Default_PublishFailsWithServerError_IsSentAgain() throws {
    let publishExpect = XCTestExpectation(description: "Publish Response")
    let sessions = try MockURLSession.mockSession(
      for: ["internalServiceError_StatusCode", "publish_success"],
      request: AutomaticRetry.default
    )
    let client = TestPubNubFactory.make(session: sessions.session)

    client.publish(channel: "test-channel", message: "test-message") { result in
      switch result {
      case let .success(timetoken):
        XCTAssertEqual(timetoken, 15_644_265_196_692_560)
      case let .failure(error):
        XCTFail("Unexpected error: \(error)")
      }
      publishExpect.fulfill()
    }

    wait(for: [publishExpect], timeout: 5.0)
    XCTAssertEqual(sessions.mockSession.tasks.count, 2)
  }
}

private extension AutomaticRetryTests {
  func makeSubscribingClient(
    automaticRetry: AutomaticRetry,
    enableEventEngine: Bool = true,
    responses: [String]
  ) throws -> (client: PubNub, urlSession: MockURLSession) {
    var configuration = TestPubNubFactory.makeConfig(enableEventEngine: enableEventEngine)
    configuration.automaticRetry = automaticRetry
    let sessions = try MockURLSession.mockSession(for: responses)

    return (PubNub(configuration: configuration, subscribeSession: sessions.session), sessions.mockSession)
  }
}

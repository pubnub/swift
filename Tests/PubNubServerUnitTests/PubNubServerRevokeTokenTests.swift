//
//  PubNubServerRevokeTokenTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import XCTest
import PubNubSDK
import PubNubServerSDK

final class PubNubServerRevokeTokenTests: XCTestCase {
  func test_RevokeToken_WithEmptyToken_CompletesWithMissingRequiredParameter() {
    let revokeExpect = XCTestExpectation(description: "Revoke Token response")
    let server = makeServer()

    server.revokeToken("") { result in
      switch result {
      case .success:
        XCTFail("Revoke Token unexpectedly succeeded")
      case let .failure(error):
        XCTAssertEqual(error.pubNubError?.reason, .missingRequiredParameter)
      }
      revokeExpect.fulfill()
    }

    wait(for: [revokeExpect], timeout: 1.0)
  }

  func test_RevokeToken_WithEmptyTokenAndResponseQueue_CompletesOnResponseQueue() {
    let revokeExpect = XCTestExpectation(description: "Revoke Token response")
    let server = makeServer()
    let responseQueue = DispatchQueue(label: "revoke-token-response")
    let queueKey = DispatchSpecificKey<String>()
    responseQueue.setSpecific(key: queueKey, value: "revoke-token-response")

    server.revokeToken("", custom: PubNub.RequestConfiguration(responseQueue: responseQueue)) { _ in
      XCTAssertEqual(DispatchQueue.getSpecific(key: queueKey), "revoke-token-response")
      revokeExpect.fulfill()
    }

    wait(for: [revokeExpect], timeout: 1.0)
  }
}

// MARK: - Secret Key

extension PubNubServerRevokeTokenTests {
  func test_RevokeToken_WithEmptySecretKey_CompletesWithMissingSecretKey() {
    let revokeExpect = XCTestExpectation(description: "Revoke Token response")
    let server = makeServer(secretKey: "")
    let session = makeStubSession(
      statusCode: 200,
      body: #"{"status":200,"data":{"message":"Success"},"service":"Access Manager"}"#
    )

    server.revokeToken("p0F2AkF0Gl_token", custom: PubNub.RequestConfiguration(customSession: session)) { result in
      switch result {
      case .success:
        XCTFail("Revoke Token unexpectedly succeeded")
      case let .failure(error):
        XCTAssertEqual(error.pubNubError?.reason, .missingRequiredParameter)
        XCTAssertEqual(error.pubNubError?.details, ["Missing Secret Key"])
      }
      revokeExpect.fulfill()
    }

    wait(for: [revokeExpect], timeout: 1.0)
  }

  func test_RevokeToken_WithEmptySecretKey_CompletesWithoutSendingRequest() {
    let revokeExpect = XCTestExpectation(description: "Revoke Token response")
    let server = makeServer(secretKey: "")
    let sessionStream = MockSessionStream()
    let session = makeStubSession(
      statusCode: 200,
      body: #"{"status":200,"data":{"message":"Success"},"service":"Access Manager"}"#,
      sessionStream: sessionStream
    )

    server.revokeToken("p0F2AkF0Gl_token", custom: PubNub.RequestConfiguration(customSession: session)) { _ in
      revokeExpect.fulfill()
    }

    wait(for: [revokeExpect], timeout: 1.0)
    XCTAssertEqual(sessionStream.taskCount, 0)
  }
}

// MARK: - Response

extension PubNubServerRevokeTokenTests {
  func test_RevokeToken_WithSuccessResponse_CompletesWithSuccess() {
    let revokeExpect = XCTestExpectation(description: "Revoke Token response")
    let server = makeServer()
    let session = makeStubSession(
      statusCode: 200,
      body: #"{"status":200,"data":{"message":"Success"},"service":"Access Manager"}"#
    )

    server.revokeToken("p0F2AkF0Gl_token", custom: PubNub.RequestConfiguration(customSession: session)) { result in
      if case let .failure(error) = result {
        XCTFail("Unexpected error: \(error)")
      }
      revokeExpect.fulfill()
    }

    wait(for: [revokeExpect], timeout: 1.0)
  }

  func test_RevokeToken_WithForbiddenResponse_CompletesWithForbidden() {
    let revokeExpect = XCTestExpectation(description: "Revoke Token response")
    let server = makeServer()
    let session = makeStubSession(
      statusCode: 403,
      body: #"{"status":403,"error":{"message":"Signature mismatch.","source":"authz"},"service":"Access Manager"}"#
    )

    server.revokeToken("p0F2AkF0Gl_token", custom: PubNub.RequestConfiguration(customSession: session)) { result in
      switch result {
      case .success:
        XCTFail("Revoke Token unexpectedly succeeded")
      case let .failure(error):
        XCTAssertEqual(error.pubNubError?.reason, .forbidden)
      }
      revokeExpect.fulfill()
    }

    wait(for: [revokeExpect], timeout: 1.0)
  }
}

// MARK: - Custom configuration

extension PubNubServerRevokeTokenTests {
  func test_RevokeToken_WithCustomConfigurationOfAnotherPublishKey_CompletesWithInvalidArguments() {
    let revokeExpect = XCTestExpectation(description: "Revoke Token response")
    let server = makeServer()
    let session = makeStubSession(
      statusCode: 200,
      body: #"{"status":200,"data":{"message":"Success"},"service":"Access Manager"}"#
    )

    server.revokeToken(
      "p0F2AkF0Gl_token",
      custom: PubNub.RequestConfiguration(
        customSession: session,
        customConfiguration: PubNubConfiguration(
          publishKey: "other-pub-key",
          subscribeKey: "sub-key",
          userId: "server-user"
        )
      )
    ) { result in
      switch result {
      case .success:
        XCTFail("Revoke Token unexpectedly succeeded")
      case let .failure(error):
        XCTAssertEqual(error.pubNubError?.reason, .invalidArguments)
      }
      revokeExpect.fulfill()
    }

    wait(for: [revokeExpect], timeout: 1.0)
  }
}

// MARK: - Automatic retry

extension PubNubServerRevokeTokenTests {
  func test_RevokeToken_WithServerErrorOnRetryingSession_CompletesWithoutRetrying() {
    let revokeExpect = XCTestExpectation(description: "Revoke Token response")
    let server = makeServer()
    let sessionStream = MockSessionStream()
    let session = makeStubSession(
      statusCode: 500,
      body: #"{"status":500,"error":true,"message":"Internal Server Error"}"#,
      retrying: AutomaticRetry(),
      sessionStream: sessionStream
    )

    server.revokeToken("p0F2AkF0Gl_token", custom: PubNub.RequestConfiguration(customSession: session)) { result in
      switch result {
      case .success:
        XCTFail("Revoke Token unexpectedly succeeded")
      case let .failure(error):
        XCTAssertEqual(error.pubNubError?.reason, .internalServiceError)
        XCTAssertEqual(sessionStream.retryCount, 0)
      }
      revokeExpect.fulfill()
    }

    wait(for: [revokeExpect], timeout: 1.0)
  }
}

// MARK: - Helpers

private extension PubNubServerRevokeTokenTests {
  func makeServer(secretKey: String = "sec-key-test-only") -> PubNubServer {
    PubNubServer(
      configuration: PubNubConfiguration(publishKey: "pub-key", subscribeKey: "sub-key", userId: "server-user"),
      secretKey: secretKey
    )
  }
}

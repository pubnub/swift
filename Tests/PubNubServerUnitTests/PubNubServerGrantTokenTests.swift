//
//  PubNubServerGrantTokenTests.swift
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

final class PubNubServerGrantTokenTests: XCTestCase {
  func test_GrantToken_WithNoResourcesOrPatterns_CompletesWithMissingRequiredParameter() {
    let grantExpect = XCTestExpectation(description: "Grant Token response")
    let server = makeServer()

    server.grantToken(ttl: 60) { result in
      switch result {
      case .success:
        XCTFail("Grant Token unexpectedly succeeded")
      case let .failure(error):
        XCTAssertEqual(error.pubNubError?.reason, .missingRequiredParameter)
      }
      grantExpect.fulfill()
    }

    wait(for: [grantExpect], timeout: 1.0)
  }

  func test_GrantToken_WithEmptyGrantAndResponseQueue_CompletesOnResponseQueue() {
    let grantExpect = XCTestExpectation(description: "Grant Token response")
    let server = makeServer()
    let responseQueue = DispatchQueue(label: "grant-token-response")
    let queueKey = DispatchSpecificKey<String>()
    responseQueue.setSpecific(key: queueKey, value: "grant-token-response")

    server.grantToken(ttl: 60, custom: PubNub.RequestConfiguration(responseQueue: responseQueue)) { _ in
      XCTAssertEqual(DispatchQueue.getSpecific(key: queueKey), "grant-token-response")
      grantExpect.fulfill()
    }

    wait(for: [grantExpect], timeout: 1.0)
  }
}

// MARK: - Secret Key

extension PubNubServerGrantTokenTests {
  func test_GrantToken_WithEmptySecretKey_CompletesWithMissingSecretKey() {
    let grantExpect = XCTestExpectation(description: "Grant Token response")
    let server = makeServer(secretKey: "")
    let session = makeStubSession(
      statusCode: 200,
      body: #"{"status":200,"data":{"message":"Success","token":"p0F2AkF0Gl_token"},"service":"Access Manager"}"#
    )

    server.grantToken(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["ch-1": .read]),
      custom: PubNub.RequestConfiguration(customSession: session)
    ) { result in
      switch result {
      case .success:
        XCTFail("Grant Token unexpectedly succeeded")
      case let .failure(error):
        XCTAssertEqual(error.pubNubError?.reason, .missingRequiredParameter)
        XCTAssertEqual(error.pubNubError?.details, ["Missing Secret Key"])
      }
      grantExpect.fulfill()
    }

    wait(for: [grantExpect], timeout: 1.0)
  }

  func test_GrantToken_WithEmptySecretKey_CompletesWithoutSendingRequest() {
    let grantExpect = XCTestExpectation(description: "Grant Token response")
    let server = makeServer(secretKey: "")
    let sessionStream = MockSessionStream()
    let session = makeStubSession(
      statusCode: 200,
      body: #"{"status":200,"data":{"message":"Success","token":"p0F2AkF0Gl_token"},"service":"Access Manager"}"#,
      sessionStream: sessionStream
    )

    server.grantToken(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["ch-1": .read]),
      custom: PubNub.RequestConfiguration(customSession: session)
    ) { _ in
      grantExpect.fulfill()
    }

    wait(for: [grantExpect], timeout: 1.0)
    XCTAssertEqual(sessionStream.taskCount, 0)
  }
}

// MARK: - Response

extension PubNubServerGrantTokenTests {
  func test_GrantToken_WithSuccessResponse_CompletesWithToken() {
    let grantExpect = XCTestExpectation(description: "Grant Token response")
    let server = makeServer()
    let session = makeStubSession(
      statusCode: 200,
      body: #"{"status":200,"data":{"message":"Success","token":"p0F2AkF0Gl_token"},"service":"Access Manager"}"#
    )

    server.grantToken(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["ch-1": .read]),
      custom: PubNub.RequestConfiguration(customSession: session)
    ) { result in
      switch result {
      case let .success(token):
        XCTAssertEqual(token, "p0F2AkF0Gl_token")
      case let .failure(error):
        XCTFail("Unexpected error: \(error)")
      }
      grantExpect.fulfill()
    }

    wait(for: [grantExpect], timeout: 1.0)
  }

  func test_GrantToken_WithForbiddenResponse_CompletesWithForbidden() {
    let grantExpect = XCTestExpectation(description: "Grant Token response")
    let server = makeServer()
    let session = makeStubSession(
      statusCode: 403,
      body: #"{"status":403,"error":{"message":"Signature mismatch.","source":"authz"},"service":"Access Manager"}"#
    )

    server.grantToken(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["ch-1": .read]),
      custom: PubNub.RequestConfiguration(customSession: session)
    ) { result in
      switch result {
      case .success:
        XCTFail("Grant Token unexpectedly succeeded")
      case let .failure(error):
        XCTAssertEqual(error.pubNubError?.reason, .forbidden)
      }
      grantExpect.fulfill()
    }

    wait(for: [grantExpect], timeout: 1.0)
  }
}

// MARK: - Permissions

extension PubNubServerGrantTokenTests {
  func test_GrantToken_WithDataSyncAllOnDataSyncEntity_CompletesWithToken() {
    let grantExpect = XCTestExpectation(description: "Grant Token response")
    let server = makeServer()
    let session = makeStubSession(
      statusCode: 200,
      body: #"{"status":200,"data":{"message":"Success","token":"p0F2AkF0Gl_token"},"service":"Access Manager"}"#
    )

    server.grantToken(
      ttl: 60,
      resources: PubNubServer.TokenResources(dataSyncEntities: ["vehicle.corolla": .dataSyncAll]),
      custom: PubNub.RequestConfiguration(customSession: session)
    ) { result in
      switch result {
      case let .success(token):
        XCTAssertEqual(token, "p0F2AkF0Gl_token")
      case let .failure(error):
        XCTFail("Unexpected error: \(error)")
      }
      grantExpect.fulfill()
    }

    wait(for: [grantExpect], timeout: 1.0)
  }
}

// MARK: - Custom configuration

extension PubNubServerGrantTokenTests {
  func test_GrantToken_WithCustomConfigurationOfAnotherPublishKey_CompletesWithInvalidArguments() {
    let grantExpect = XCTestExpectation(description: "Grant Token response")
    let server = makeServer()
    let session = makeStubSession(
      statusCode: 200,
      body: #"{"status":200,"data":{"message":"Success","token":"p0F2AkF0Gl_token"},"service":"Access Manager"}"#
    )

    server.grantToken(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["ch-1": .read]),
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
        XCTFail("Grant Token unexpectedly succeeded")
      case let .failure(error):
        XCTAssertEqual(error.pubNubError?.reason, .invalidArguments)
      }
      grantExpect.fulfill()
    }

    wait(for: [grantExpect], timeout: 1.0)
  }

  func test_GrantToken_WithCustomPublishKeyOnClientWithoutPublishKey_CompletesWithoutSendingRequest() {
    let grantExpect = XCTestExpectation(description: "Grant Token response")
    let server = PubNubServer(
      configuration: PubNubConfiguration(publishKey: nil, subscribeKey: "sub-key", userId: "server-user"),
      secretKey: "sec-key-test-only"
    )
    let sessionStream = MockSessionStream()
    let session = makeStubSession(
      statusCode: 200,
      body: #"{"status":200,"data":{"message":"Success","token":"p0F2AkF0Gl_token"},"service":"Access Manager"}"#,
      sessionStream: sessionStream
    )

    server.grantToken(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["ch-1": .read]),
      custom: PubNub.RequestConfiguration(
        customSession: session,
        customConfiguration: PubNubConfiguration(publishKey: "pub-key", subscribeKey: "sub-key", userId: "server-user")
      )
    ) { _ in
      grantExpect.fulfill()
    }

    wait(for: [grantExpect], timeout: 1.0)
    XCTAssertEqual(sessionStream.taskCount, 0)
  }

  func test_GrantToken_WithCustomConfigurationOfSamePublishKey_CompletesWithToken() {
    let grantExpect = XCTestExpectation(description: "Grant Token response")
    let server = makeServer()
    let session = makeStubSession(
      statusCode: 200,
      body: #"{"status":200,"data":{"message":"Success","token":"p0F2AkF0Gl_token"},"service":"Access Manager"}"#
    )

    server.grantToken(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["ch-1": .read]),
      custom: PubNub.RequestConfiguration(
        customSession: session,
        customConfiguration: PubNubConfiguration(publishKey: "pub-key", subscribeKey: "sub-key", userId: "other-user")
      )
    ) { result in
      switch result {
      case let .success(token):
        XCTAssertEqual(token, "p0F2AkF0Gl_token")
      case let .failure(error):
        XCTFail("Unexpected error: \(error)")
      }
      grantExpect.fulfill()
    }

    wait(for: [grantExpect], timeout: 1.0)
  }
}

// MARK: - Automatic retry

extension PubNubServerGrantTokenTests {
  func test_GrantToken_WithServerErrorOnRetryingSession_CompletesWithoutRetrying() {
    let grantExpect = XCTestExpectation(description: "Grant Token response")
    let server = makeServer()
    let sessionStream = MockSessionStream()
    let session = makeStubSession(
      statusCode: 500,
      body: #"{"status":500,"error":true,"message":"Internal Server Error"}"#,
      retrying: AutomaticRetry(),
      sessionStream: sessionStream
    )

    server.grantToken(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["ch-1": .read]),
      custom: PubNub.RequestConfiguration(customSession: session)
    ) { result in
      switch result {
      case .success:
        XCTFail("Grant Token unexpectedly succeeded")
      case let .failure(error):
        XCTAssertEqual(error.pubNubError?.reason, .internalServiceError)
        XCTAssertEqual(sessionStream.retryCount, 0)
      }
      grantExpect.fulfill()
    }

    wait(for: [grantExpect], timeout: 1.0)
  }

  func test_GrantToken_WithNetworkErrorOnRetryingSession_CompletesWithoutRetrying() {
    let grantExpect = XCTestExpectation(description: "Grant Token response")
    let server = makeServer()
    let sessionStream = MockSessionStream()
    let session = makeStubSession(failingWith: .timedOut, retrying: AutomaticRetry(), sessionStream: sessionStream)

    server.grantToken(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["ch-1": .read]),
      custom: PubNub.RequestConfiguration(customSession: session)
    ) { result in
      switch result {
      case .success:
        XCTFail("Grant Token unexpectedly succeeded")
      case let .failure(error):
        XCTAssertEqual(error.pubNubError?.reason, .timedOut)
        XCTAssertEqual(sessionStream.retryCount, 0)
      }
      grantExpect.fulfill()
    }

    wait(for: [grantExpect], timeout: 1.0)
  }
}

// MARK: - Helpers

private extension PubNubServerGrantTokenTests {
  func makeServer(secretKey: String = "sec-key-test-only") -> PubNubServer {
    PubNubServer(
      configuration: PubNubConfiguration(publishKey: "pub-key", subscribeKey: "sub-key", userId: "server-user"),
      secretKey: secretKey
    )
  }
}

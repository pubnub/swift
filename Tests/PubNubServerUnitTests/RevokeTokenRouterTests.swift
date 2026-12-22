//
//  RevokeTokenRouterTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import XCTest
import PubNubSDK
@testable import PubNubServerSDK

final class RevokeTokenRouterTests: XCTestCase {
  private let configuration = PubNubConfiguration(
    publishKey: "pub-key",
    subscribeKey: "sub-key",
    userId: "server-user"
  )
  private let signingKeys = SigningKeys(publishKey: "pub-key", secretKeyExists: true)
  private let signingKeysWithoutSecretKey = SigningKeys(publishKey: "pub-key", secretKeyExists: false)

  func test_RevokeToken_WithToken_BuildsDeleteToTokenPathWithoutBody() throws {
    let router = RevokeTokenRouter(token: "p0F2AkF0Gl_token-1.a", signingKeys: signingKeys, configuration: configuration)

    let request = try router.asURLRequest.get()

    XCTAssertEqual(request.httpMethod, "DELETE")
    XCTAssertEqual(try percentEncodedPath(of: request), "/v3/pam/sub-key/grant/p0F2AkF0Gl_token-1.a")
    XCTAssertNil(request.httpBody)
  }

  func test_RevokeToken_WithClientAuthToken_SendsDefaultQueryItemsWithoutAuth() throws {
    var configuration = configuration
    configuration.authToken = "client-token"
    let router = RevokeTokenRouter(token: "p0F2AkF0Gl_token", signingKeys: signingKeys, configuration: configuration)

    let request = try router.asURLRequest.get()

    let queryItems = try XCTUnwrap(URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false)?.queryItems)
    XCTAssertEqual(queryItems.map(\.name), ["pnsdk", "uuid"])
    XCTAssertEqual(queryItems.first { $0.name == "uuid" }?.value, "server-user")
  }

  func test_RevokeToken_WithReservedCharactersInToken_EncodesTokenCanonically() throws {
    let router = RevokeTokenRouter(token: "a+b/c=d!~*'() é%", signingKeys: signingKeys, configuration: configuration)

    let request = try router.asURLRequest.get()

    XCTAssertEqual(
      try percentEncodedPath(of: request),
      "/v3/pam/sub-key/grant/a%2Bb%2Fc%3Dd%21%7E%2A%27%28%29%20%C3%A9%25"
    )
  }
}

// MARK: - Validation

extension RevokeTokenRouterTests {
  func test_RevokeToken_WithEmptyToken_FailsWithMissingRequiredParameter() {
    let router = RevokeTokenRouter(token: "", signingKeys: signingKeys, configuration: configuration)

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .missingRequiredParameter)
    XCTAssertEqual(error?.details, ["Revoke Token requires a non-empty Token"])
  }

  func test_RevokeToken_WithEmptyToken_FailsToBuildRequest() {
    let router = RevokeTokenRouter(token: "", signingKeys: signingKeys, configuration: configuration)

    let result = router.asURLRequest

    XCTAssertThrowsError(try result.get()) { error in
      XCTAssertEqual(error.pubNubError?.reason, .missingRequiredParameter)
    }
  }

  func test_RevokeToken_WithMissingSubscribeKey_FailsWithMissingSubscribeKey() {
    let router = RevokeTokenRouter(
      token: "p0F2AkF0Gl_token",
      signingKeys: signingKeys,
      configuration: PubNubConfiguration(publishKey: "pub-key", subscribeKey: "", userId: "server-user")
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .missingSubscribeKey)
  }

  func test_RevokeToken_WithMissingPublishKey_FailsWithMissingPublishKey() {
    let router = RevokeTokenRouter(
      token: "p0F2AkF0Gl_token",
      signingKeys: signingKeys,
      configuration: PubNubConfiguration(publishKey: nil, subscribeKey: "sub-key", userId: "server-user")
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .missingPublishKey)
  }

  func test_RevokeToken_WithMissingPublishAndSubscribeKeys_FailsWithMissingPublishAndSubscribeKey() {
    let router = RevokeTokenRouter(
      token: "p0F2AkF0Gl_token",
      signingKeys: signingKeys,
      configuration: PubNubConfiguration(publishKey: "", subscribeKey: "", userId: "server-user")
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .missingPublishAndSubscribeKey)
  }

  func test_RevokeToken_WithMissingPublishKeyAndEmptyToken_FailsWithMissingPublishKey() {
    let router = RevokeTokenRouter(
      token: "",
      signingKeys: signingKeys,
      configuration: PubNubConfiguration(publishKey: nil, subscribeKey: "sub-key", userId: "server-user")
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .missingPublishKey)
  }

  func test_RevokeToken_WithoutSecretKey_FailsWithMissingRequiredParameter() {
    let router = RevokeTokenRouter(
      token: "p0F2AkF0Gl_token",
      signingKeys: signingKeysWithoutSecretKey,
      configuration: configuration
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .missingRequiredParameter)
    XCTAssertEqual(error?.details, ["Missing Secret Key"])
  }

  func test_RevokeToken_WithoutSecretKeyAndWithEmptyToken_FailsWithMissingSecretKey() {
    let router = RevokeTokenRouter(token: "", signingKeys: signingKeysWithoutSecretKey, configuration: configuration)

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .missingRequiredParameter)
    XCTAssertEqual(error?.details, ["Missing Secret Key"])
  }

  func test_RevokeToken_WithoutSecretKeyAndWithMissingPublishKey_FailsWithMissingPublishKey() {
    let router = RevokeTokenRouter(
      token: "p0F2AkF0Gl_token",
      signingKeys: signingKeysWithoutSecretKey,
      configuration: PubNubConfiguration(publishKey: nil, subscribeKey: "sub-key", userId: "server-user")
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .missingPublishKey)
  }

  func test_RevokeToken_WithoutSecretKey_FailsToBuildRequest() {
    let router = RevokeTokenRouter(
      token: "p0F2AkF0Gl_token",
      signingKeys: signingKeysWithoutSecretKey,
      configuration: configuration
    )

    let result = router.asURLRequest

    XCTAssertThrowsError(try result.get()) { error in
      XCTAssertEqual(error.pubNubError?.reason, .missingRequiredParameter)
    }
  }
}

// MARK: - Signing keys

extension RevokeTokenRouterTests {
  func test_RevokeToken_WithPublishKeyDifferentFromSigningKeys_FailsWithInvalidArguments() {
    let router = RevokeTokenRouter(
      token: "p0F2AkF0Gl_token",
      signingKeys: SigningKeys(publishKey: "other-pub-key", secretKeyExists: true),
      configuration: configuration
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .invalidArguments)
    XCTAssertEqual(
      error?.details,
      ["The request's Publish Key differs from the Publish Key of the configuration the client was created with, "
        + "which its Signature carries"]
    )
  }

  func test_RevokeToken_WithDifferentPublishKeyAndEmptyToken_FailsWithInvalidArguments() {
    let router = RevokeTokenRouter(
      token: "",
      signingKeys: SigningKeys(publishKey: "other-pub-key", secretKeyExists: true),
      configuration: configuration
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .invalidArguments)
  }

  func test_RevokeToken_WithDifferentPublishKey_FailsToBuildRequest() {
    let router = RevokeTokenRouter(
      token: "p0F2AkF0Gl_token",
      signingKeys: SigningKeys(publishKey: "other-pub-key", secretKeyExists: true),
      configuration: configuration
    )

    let result = router.asURLRequest

    XCTAssertThrowsError(try result.get()) { error in
      XCTAssertEqual(error.pubNubError?.reason, .invalidArguments)
    }
  }
}

// MARK: - Helpers

private extension RevokeTokenRouterTests {
  func percentEncodedPath(of request: URLRequest) throws -> String {
    let url = try XCTUnwrap(request.url)
    return try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)).percentEncodedPath
  }
}

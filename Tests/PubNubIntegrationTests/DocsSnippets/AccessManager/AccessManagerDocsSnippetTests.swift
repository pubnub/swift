//
//  AccessManagerDocsSnippetTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

// snippet.import
import PubNubSDK

// snippet.end
// lint: compile-only the sample's import, compiled with the test target

import PubNubServerSDK
import XCTest

/// Live tests for the Access Manager samples of the docs.
///
/// The parse-token and set-token samples take a token the server grants. Each test mints one with the secret key of its
/// keyset, outside the sample's region, and runs the sample against it.
/// The parse-token-data-sync sample reads a DataSync token minted on the datasync keyset.
final class AccessManagerDocsSnippetTests: XCTestCase {
  func test_PubNubInit_DemoConfiguration_ReportsConfiguredValues() throws {
    // Act
    // snippet.pubnub
    // Initializes a PubNub object with the configuration
    let pubnub = PubNub(
      configuration: PubNubConfiguration(
        publishKey: "demo",
        subscribeKey: "demo",
        userId: "myUniqueUserId"
      )
    )

    // snippet.end

    // Assert
    XCTAssertEqual(pubnub.configuration.publishKey, "demo")
    XCTAssertEqual(pubnub.configuration.subscribeKey, "demo")
    XCTAssertEqual(pubnub.configuration.userId, "myUniqueUserId")
    let live = try docsLiveCopy(of: pubnub.configuration, role: .pam)
    let recorderMark = live.recorder.mark()
    let timetoken = docsSetUp("Time: the live copy of the sample's configuration") { done in
      live.pubnub.time { done($0) }
    }
    XCTAssertNotNil(timetoken)
    docsAssertRecorded("Time", in: live.recorder, since: recorderMark)
  }

  func test_ParseTokenDataSync_GrantedEntity_PrintsTheEntityPermissions() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let keys = try DocsEnvironment.keys(for: .datasync)
    let entityId = try XCTUnwrap(DocsResources.accessManagerDataSync.dataSyncEntities.first, "Access Manager: no entity id")
    let grantedToken = try DocsTokens.token(
      for: keys,
      secretKey: try XCTUnwrap(keys.secretKey, "Access Manager: no secret key for the datasync keyset"),
      grant: DataSyncGrant(
        resources: PubNubServer.TokenResources(dataSyncEntities: [entityId: .dataSyncAll]),
        ttl: 90
      )
    )
    let capture = docsCaptureStdout()

    // Act
    // snippet.parse-token-data-sync
    // grantedToken comes from your server. The Swift SDK has no grant API, so your server makes the
    // grant call and passes the token string to the app
    if let token = pubnub.parse(token: grantedToken) {
      print("Entity permissions: \(token.resources.dataSyncEntities)")
      print("Membership permissions: \(token.resources.dataSyncMemberships)")
      print("Relationship permissions: \(token.resources.dataSyncRelationships)")
    }
    // snippet.end

    // Assert
    let text = capture.stop()
    let parsed = try XCTUnwrap(pubnub.parse(token: grantedToken), "Access Manager: the granted token did not parse")
    XCTAssertEqual(
      parsed.resources.dataSyncEntities,
      [entityId: PAMPermission.dataSyncAll],
      "Access Manager: the parsed entity permissions are not the granted ones"
    )
    let expected = "Entity permissions: \(parsed.resources.dataSyncEntities)\n"
      + "Membership permissions: \(parsed.resources.dataSyncMemberships)\n"
      + "Relationship permissions: \(parsed.resources.dataSyncRelationships)\n"
    XCTAssertEqual(text, expected, "Access Manager: the printed DataSync permissions differ: \(DocsRedact.redact(text))")
  }

  func test_ParseToken_GrantedToken_PrintsTheTokenFields() throws {
    // Arrange
    let client = try docsClient(.pam)
    let pubnub = client.pubnub
    let keys = try DocsEnvironment.keys(for: .pam)
    let grantedToken = try DocsTokens.token(
      for: keys,
      secretKey: try XCTUnwrap(keys.secretKey, "Access Manager: no secret key for the pam keyset"),
      grant: DataSyncGrant(
        patterns: DocsTokens.fullAccess.patterns,
        userPatterns: DocsTokens.fullAccess.userPatterns,
        ttl: 90,
        authorizedUserId: pubnub.configuration.userId
      )
    )
    let capture = docsCaptureStdout()

    // Act
    // snippet.parse-token
    // grantedToken comes from your server. The Swift SDK has no grant API, so your server makes the
    // grant call and passes the token string to the app
    if let token = pubnub.parse(token: grantedToken) {
      print("The token authorizes \(String(describing: token.authorizedUUID))")
      print("The token was issued at \(token.timestamp) with a ttl of \(token.ttl)")
    } else {
      print("The token could not be parsed")
    }
    // snippet.end

    // Assert
    let text = capture.stop()
    let parsed = try XCTUnwrap(pubnub.parse(token: grantedToken), "Access Manager: the granted token did not parse")
    XCTAssertEqual(parsed.ttl, 90, "Access Manager: the parsed ttl is not the granted ttl")
    XCTAssertEqual(
      parsed.authorizedUUID,
      pubnub.configuration.userId,
      "Access Manager: the parsed authorized user is not the granted one"
    )
    XCTAssertEqual(
      parsed.patterns.channels[".*"],
      PAMPermission.dataSyncAll,
      "Access Manager: the parsed channel pattern is not the granted one"
    )
    let expected = "The token authorizes \(String(describing: parsed.authorizedUUID))\n"
      + "The token was issued at \(parsed.timestamp) with a ttl of \(parsed.ttl)\n"
    XCTAssertEqual(text, expected, "Access Manager: the printed token fields differ: \(DocsRedact.redact(text))")
  }

  func test_SetToken_GrantedToken_DataSyncReadSucceedsWithTheToken() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let keys = try DocsEnvironment.keys(for: .datasync)
    let grantedToken = try DocsTokens.token(
      for: keys,
      secretKey: try XCTUnwrap(keys.secretKey, "Access Manager: no secret key for the datasync keyset"),
      grant: DataSyncGrant(
        patterns: DocsTokens.fullAccess.patterns,
        userPatterns: DocsTokens.fullAccess.userPatterns,
        ttl: 90
      )
    )
    XCTAssertNotEqual(
      pubnub.configuration.authToken,
      grantedToken,
      "Access Manager: the client already holds the granted token"
    )

    // Act
    // snippet.set-token
    // grantedToken comes from your server. The Swift SDK has no grant API, so your server makes the
    // grant call and passes the token string to the app
    // Store the token, so the client sends it with its requests
    pubnub.set(token: grantedToken)
    // snippet.end

    // Assert
    XCTAssertEqual(
      pubnub.configuration.authToken,
      grantedToken,
      "Access Manager: set(token:) did not store the granted token"
    )
    let recorderMark = client.recorder.mark()
    let listed = docsSetUp("Access Manager: DataSync users with the granted token") { done in
      pubnub.dataSync.getUsers(limit: 1) { done($0) }
    }
    XCTAssertNotNil(listed)
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
  }
}

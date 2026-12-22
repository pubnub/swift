//
//  AccessManagerServerDocsSnippetTests.swift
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
import PubNubServerSDK

// snippet.end
// lint: compile-only the samples' imports, compiled with the test target

import XCTest

/// Live tests for the Server SDK samples of the Access Manager docs.
///
/// A `PubNubServer` client takes no custom session, so no request recorder sees its requests. Each sample hands its
/// result to the test on a hidden line instead. The samples never print a token, because the run log keeps their output.
final class AccessManagerServerDocsSnippetTests: XCTestCase {
  func test_ServerClient_SecretKey_SignsRequestsWithoutAToken() throws {
    // Act
    // snippet.server-client
    // Creates a server client that signs its requests with the Secret Key.
    // Keep the Secret Key on your servers; never ship it in an app you distribute to end users.
    let server = PubNubServer(
      configuration: PubNubConfiguration(
        publishKey: "demo",
        subscribeKey: "demo",
        userId: "myUniqueUserId"
      ),
      secretKey: "mySecretKey"
    )
    // snippet.end

    // Assert
    XCTAssertEqual(server.pubnub.configuration.publishKey, "demo")
    XCTAssertEqual(server.pubnub.configuration.subscribeKey, "demo")
    XCTAssertEqual(server.pubnub.configuration.userId, "myUniqueUserId")
    let live = try docsLiveServer(of: server.pubnub.configuration, role: .pam)
    XCTAssertNil(live.pubnub.configuration.authToken, "Access Manager: the server client holds a token")
    let timetoken = docsSetUp("Access Manager: signed fire without a token", retry: .nonIdempotent) { done in
      live.pubnub.fire(channel: "my-channel", message: "Hello from the server") { done($0) }
    }
    XCTAssertNotNil(timetoken)
  }

  func test_ServerPublish_SignedRequest_ReturnsTimetoken() throws {
    // Arrange
    let server = try docsServer(.pam)
    var published: Result<Timetoken, Error>?
    docsCleanUpAfterTest("Access Manager: message history of my-channel") { done in
      server.pubnub.deleteMessageHistory(from: "my-channel") { done($0) }
    }

    // Act
    // snippet.server-publish
    // Use the wrapped client for every operation; its requests are signed
    server.pubnub.publish(channel: "my-channel", message: "Hello from the server") { result in
      // snippet.hide
      published = result
      // snippet.show
      switch result {
      case let .success(timetoken):
        print("Message published at: \(timetoken)")
      case let .failure(error):
        print("Publish failed: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    let timetoken = try XCTUnwrap(successValue("Access Manager: signed publish", of: published))
    XCTAssertGreaterThan(timetoken, 0)
  }

  func test_GrantToken_ChannelsGroupsAndUserIds_ParsesBackWithTheGrantedPermissions() throws {
    // Arrange
    let server = try docsServer(.pam)
    var granted: Result<String, Error>?

    // Act
    // snippet.grant-token
    // Issues a Token, valid for 15 minutes, that only the User ID "thomas_anderson" may use
    server.grantToken(
      ttl: 15,
      authorizedUserId: "thomas_anderson",
      resources: PubNubServer.TokenResources(
        channels: ["channel-a": [.read, .write]],
        groups: ["channel-group-b": .read],
        uuids: ["uuid-c": [.get, .update]]
      ),
      patterns: PubNubServer.TokenResources(
        channels: ["room-.*": .read]
      ),
      meta: ["role": "moderator"]
    ) { result in
      // snippet.hide
      granted = result
      // snippet.show
      switch result {
      case let .success(token):
        // Send the Token to the client, which sets it with `pubnub.set(token:)`
        print("Granted a Token of \(token.count) characters")
      case let .failure(error):
        print("Grant Token failed: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    let token = try XCTUnwrap(successValue("Access Manager: grant token", of: granted))
    let parsed = try XCTUnwrap(server.pubnub.parse(token: token), "Access Manager: the granted token did not parse")
    XCTAssertEqual(parsed.ttl, 15)
    XCTAssertEqual(parsed.authorizedUUID, "thomas_anderson")
    XCTAssertEqual(parsed.meta, ["role": "moderator"])
    XCTAssertEqual(parsed.resources.channels, ["channel-a": [.read, .write]])
    XCTAssertEqual(parsed.resources.groups, ["channel-group-b": .read])
    XCTAssertEqual(parsed.resources.uuids, ["uuid-c": [.get, .update]])
    XCTAssertEqual(parsed.patterns.channels, ["room-.*": .read])
  }

  func test_GrantTokenDataSync_FleetPatterns_ParsesBackWithTheGrantedPermissions() throws {
    // Arrange
    let server = try docsServer(.datasync)
    var granted: Result<String, Error>?

    // Act
    // snippet.grant-token-data-sync
    // Issues a Token, valid for 60 minutes, that lets the User ID "thomas_anderson" read and change
    // the DataSync entities and relationships whose IDs start with "fleet-", and read their memberships
    server.grantToken(
      ttl: 60,
      authorizedUserId: "thomas_anderson",
      patterns: PubNubServer.TokenResources(
        dataSyncEntities: ["^fleet-.*": [.get, .create, .update, .delete]],
        dataSyncRelationships: ["^fleet-.*": [.get, .create, .update, .delete]],
        dataSyncMemberships: ["^fleet-.*": .get]
      )
    ) { result in
      // snippet.hide
      granted = result
      // snippet.show
      switch result {
      case let .success(token):
        // Send the Token to the client, which sets it with `pubnub.set(token:)`
        print("Granted a Token of \(token.count) characters")
      case let .failure(error):
        print("Grant Token failed: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    let token = try XCTUnwrap(successValue("Access Manager: grant DataSync token", of: granted))
    let parsed = try XCTUnwrap(server.pubnub.parse(token: token), "Access Manager: the granted token did not parse")
    XCTAssertEqual(parsed.ttl, 60)
    XCTAssertEqual(parsed.authorizedUUID, "thomas_anderson")
    XCTAssertEqual(parsed.patterns.dataSyncEntities, ["^fleet-.*": [.get, .create, .update, .delete]])
    XCTAssertEqual(parsed.patterns.dataSyncRelationships, ["^fleet-.*": [.get, .create, .update, .delete]])
    XCTAssertEqual(parsed.patterns.dataSyncMemberships, ["^fleet-.*": .get])
  }

  /// Needs token revoke enabled on the pam keyset. A revocation can take a minute to apply, so the test checks only
  /// that Access Manager accepts it.
  func test_RevokeToken_GrantedToken_IsAccepted() throws {
    // Arrange
    let server = try docsServer(.pam)
    let token = try XCTUnwrap(
      docsSetUp("Access Manager: grant the token to revoke") { done in
        server.grantToken(
          ttl: 15,
          resources: PubNubServer.TokenResources(channels: ["channel-a": .read])
        ) { done($0) }
      }
    )
    var revoked: Result<Void, Error>?

    // Act
    // snippet.revoke-token
    // Invalidates a Token that `grantToken` issued, before its TTL expires
    server.revokeToken(token) { result in
      // snippet.hide
      revoked = result
      // snippet.show
      switch result {
      case .success:
        print("Token revoked")
      case let .failure(error):
        print("Revoke Token failed: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    XCTAssertNotNil(successValue("Access Manager: revoke token", of: revoked))
  }

  /// Waits for the result a sample's completion stored, and returns its value. Fails the test, with every key and token
  /// redacted, when the result is a failure or does not arrive.
  private func successValue<Value>(
    _ description: String,
    of result: @autoclosure @escaping () -> Result<Value, Error>?,
    file: StaticString = #filePath,
    line: UInt = #line
  ) -> Value? {
    _ = docsWaitUntil(description, timeout: 25) { result() != nil }
    switch result() {
    case let .success(value):
      return value
    case let .failure(error):
      XCTFail("\(description) failed: \(DocsRedact.redact(String(describing: error)))", file: file, line: line)
      return nil
    case nil:
      XCTFail("\(description) got no answer", file: file, line: line)
      return nil
    }
  }
}

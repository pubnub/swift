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
import PubNubSDK
import XCTest

/// Live tests for the Access Manager samples in `Snippets/AccessManager/access-manager.swift`.
///
/// The samples use the placeholder token `#yourAuthToken`, which is not a valid token. The three samples that take it
/// are labelled `exception` in `snippet-exceptions.json`. Their tests run the region as published and assert what the
/// placeholder does: nothing is printed, the token does not parse, and the server refuses the call.
/// The set-token test also proves the mechanism with a real token minted in test arrange, outside the sample.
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
    let timetoken = docsSetUp("Time: the live copy of the sample's configuration") { done in
      live.pubnub.time { done($0) }
    }
    XCTAssertNotNil(timetoken)
    docsAssertRecorded("Time", in: live.recorder)
  }

  func test_ParseTokenDataSync_PlaceholderToken_PrintsNothingAndDoesNotParse() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let capture = docsCaptureStdout()

    // Act
    // snippet.parse-token-data-sync
    // Read the DataSync permissions embedded in a token
    if let token = pubnub.parse(token: "#yourAuthToken") {
      print("Entity permissions: \(token.resources.dataSyncEntities)")
      print("Membership permissions: \(token.resources.dataSyncMemberships)")
      print("Relationship permissions: \(token.resources.dataSyncRelationships)")
    }
    // snippet.end

    // Assert
    let text = capture.stop()
    XCTAssertEqual(text, "", "Access Manager: the placeholder token printed \(DocsRedact.redact(text))")
    XCTAssertNil(pubnub.parse(token: "#yourAuthToken"), "Access Manager: the placeholder token parsed")
  }

  func test_ParseToken_PlaceholderToken_DoesNotParse() throws {
    // Arrange
    let client = try docsClient(.pam)
    let pubnub = client.pubnub

    // Act
    // snippet.parse-token
    // Parse an existing token
    pubnub.parse(token: "#yourAuthToken")
    // snippet.end

    // Assert
    XCTAssertNil(pubnub.parse(token: "#yourAuthToken"), "Access Manager: the placeholder token parsed")
  }

  func test_SetToken_PlaceholderToken_ServerRefusesThePublish() throws {
    // Arrange
    let keys = try DocsEnvironment.keys(for: .pam)
    let recorder = DocsRequestRecorder()
    let pubnub = PubNub(
      configuration: PubNubConfiguration(
        publishKey: keys.publishKey,
        subscribeKey: keys.subscribeKey,
        userId: "docs-snippets-user",
        origin: keys.origin
      ),
      session: HTTPSession(configuration: .pubnub, sessionStream: recorder)
    )
    addTeardownBlock {
      pubnub.disconnect()
    }
    let channel = "access-manager-channel"
    docsCleanUpAfterTest("Access Manager: history of \(channel)") { done in
      pubnub.deleteMessageHistory(from: channel) { done($0) }
    }
    let unauthorized = try XCTUnwrap(
      publishOutcome(pubnub, channel: channel),
      "Access Manager: no answer to the publish without a token"
    )
    if case .success = unauthorized {
      XCTFail("Access Manager: the keyset accepted a publish without a token, so the proof cannot show the token is used")
    }

    // Act
    // snippet.set-token
    // Update the authentication token granted by the server
    pubnub.set(token: "#yourAuthToken")
    // snippet.end

    // Assert
    XCTAssertEqual(pubnub.configuration.authToken, "#yourAuthToken")
    let placeholderOutcome = try XCTUnwrap(
      publishOutcome(pubnub, channel: channel),
      "Access Manager: no answer after set(token:)"
    )
    guard case let .failure(placeholderError) = placeholderOutcome else {
      XCTFail("Access Manager: the server accepted the placeholder token")
      return
    }
    XCTAssertEqual(
      placeholderError.pubNubError?.reason,
      .forbidden,
      "Access Manager: the placeholder token was not refused with 403"
    )
    let refusedRecord = try XCTUnwrap(
      recorder.records(named: "Publish").last,
      "Access Manager: the refused publish was not recorded"
    )
    XCTAssertEqual(
      refusedRecord.statusCode,
      403,
      "Access Manager: the recorded status of the refused publish is not 403"
    )

    // Arrange: a real token minted outside the sample, then the same publish through the same client
    let token = try XCTUnwrap(DocsTokens.fullAccessToken(for: keys), "Access Manager: no token minted for the pam keyset")
    pubnub.set(token: token)
    let accepted = try XCTUnwrap(publishOutcome(pubnub, channel: channel), "Access Manager: no answer with the minted token")
    switch accepted {
    case .success:
      break
    case let .failure(error):
      XCTFail("Access Manager: the publish was refused with the minted token: \(DocsRedact.redact(String(describing: error)))")
    }
    let acceptedRecord = try XCTUnwrap(
      recorder.records(named: "Publish").last,
      "Access Manager: the accepted publish was not recorded"
    )
    XCTAssertTrue(
      acceptedRecord.succeeded,
      "Access Manager: the recorded publish with the minted token did not succeed: "
        + DocsRedact.redact(acceptedRecord.description)
    )
  }

  /// Publishes one message to `channel` with `pubnub`. Returns the outcome, or `nil` when no answer came in time.
  private func publishOutcome(_ pubnub: PubNub, channel: String) -> Result<Void, Error>? {
    var outcome: Result<Void, Error>?
    let answered = XCTestExpectation(description: "publish to \(channel)")
    pubnub.publish(channel: channel, message: "access manager") { result in
      outcome = result.map { _ in () }
      answered.fulfill()
    }
    guard XCTWaiter().wait(for: [answered], timeout: 15) == .completed else {
      return nil
    }
    return outcome
  }
}

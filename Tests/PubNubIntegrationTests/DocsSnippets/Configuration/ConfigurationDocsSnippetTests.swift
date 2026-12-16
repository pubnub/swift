//
//  ConfigurationDocsSnippetTests.swift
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

import XCTest

/// Live tests for the configuration samples of the docs.
///
/// A sample that builds its own client with `"demo"` keys is asserted on its configuration values, and one call goes
/// through a live copy of that configuration. The encrypting samples publish through the live copy and read the message
/// back decrypted, so the crypto module is proven on the open keyset.
final class ConfigurationDocsSnippetTests: XCTestCase {
  func test_ConfigBasic_DemoConfiguration_ReportsConfiguredValues() throws {
    // Act
    // snippet.config-basic
    // Create a configuration object with the desired parameters
    let configuration = PubNubConfiguration(
      publishKey: "demo",
      subscribeKey: "demo",
      userId: "myUniqueUserId",
      heartbeatInterval: 100
    )

    // Creates a PubNub instance with the configuration specified above
    let pubnub = PubNub(
      configuration: configuration
    )
    // snippet.end

    // Assert
    XCTAssertEqual(pubnub.configuration.publishKey, "demo")
    XCTAssertEqual(pubnub.configuration.subscribeKey, "demo")
    XCTAssertEqual(pubnub.configuration.userId, "myUniqueUserId")
    XCTAssertEqual(pubnub.configuration.heartbeatInterval, 100)
    let live = try docsLiveCopy(of: pubnub.configuration, role: .open)
    let recorderMark = live.recorder.mark()
    let timetoken = docsSetUp("Time: the live copy of the sample's configuration") { done in
      live.pubnub.time { done($0) }
    }
    XCTAssertNotNil(timetoken)
    docsAssertRecorded("Time", in: live.recorder, since: recorderMark)
  }

  func test_CryptoModuleAesCbc_EncryptedLiveCopy_ReadsBackDecryptedMessage() throws {
    // Arrange
    let client = try docsClient(.open)
    let channel = "configuration-aes-channel"
    docsCleanUpAfterTest("Configuration: message history of \(channel)") { done in
      client.pubnub.deleteMessageHistory(from: channel) { done($0) }
    }

    // Act
    // snippet.crypto-module
    // Uses 256-bit AES-CBC encryption (recommended) with backward compatibility for legacy encryption
    let pubnub = PubNub(
      configuration: PubNubConfiguration(
        publishKey: "demo",
        subscribeKey: "demo",
        userId: "myUniqueUserId",
        cryptoModule: CryptoModule.aesCbcCryptoModule(with: "Be7HHAmdGinTHPulC0aLIUHx7Bna10y2")
      )
    )
    // snippet.end

    // Assert
    let live = try docsLiveCopy(of: pubnub.configuration, role: .open)
    let message = publishAndReadBack("Hello from PubNub Swift SDK", through: live, on: channel)
    XCTAssertEqual(message?.payload.codableValue.stringOptional, "Hello from PubNub Swift SDK")
  }

  func test_LegacyCryptoModule_EncryptedLiveCopy_ReadsBackDecryptedMessage() throws {
    // Arrange
    let client = try docsClient(.open)
    let channel = "configuration-legacy-channel"
    docsCleanUpAfterTest("Configuration: message history of \(channel)") { done in
      client.pubnub.deleteMessageHistory(from: channel) { done($0) }
    }

    // Act
    // snippet.legacy-crypto-module
    // Uses a legacy encryption mechanism (128-bit cipher key entropy) that is no longer recommended
    let pubnub = PubNub(
      configuration: PubNubConfiguration(
        publishKey: "demo",
        subscribeKey: "demo",
        userId: "myUniqueUserId",
        cryptoModule: CryptoModule.legacyCryptoModule(with: "Be7HHAmdGinTHPulC0aLIUHx7Bna10y2")
      )
    )
    // snippet.end

    // Assert
    let live = try docsLiveCopy(of: pubnub.configuration, role: .open)
    let message = publishAndReadBack("Hello from PubNub Swift SDK", through: live, on: channel)
    XCTAssertEqual(message?.payload.codableValue.stringOptional, "Hello from PubNub Swift SDK")
  }

  func test_AutomaticRetry_LinearPolicyExcludingMessageSend_ReportsRetryConfiguration() throws {
    // Act
    // snippet.automatic-retry
    /// Creates automatic retry behavior for failed requests with a linear backoff policy
    /// The delay parameter (4 seconds) specifies the base linear delay between retry attempts.

    /// As an example, we'll disable automatic retry for publish, signal, and fire requests.
    /// Other possible values to exclude are:
    /// - .messageSend
    /// - .subscribe
    /// - .presence
    /// - .files
    /// - .messageStorage
    /// - .channelGroups
    /// - .devicePushNotifications
    /// - .appContext
    /// - .messageActions
    let automaticRetry = AutomaticRetry(
      policy: .linear(delay: 4),
      excluded: [.messageSend]
    )

    // Creates a PubNub instance with retry mechanism enabled
    let pubnub = PubNub(
      configuration: PubNubConfiguration(
        publishKey: "demo",
        subscribeKey: "demo",
        userId: "myUniqueUserId",
        automaticRetry: automaticRetry
      )
    )
    // snippet.end

    // Assert
    XCTAssertEqual(
      pubnub.configuration.automaticRetry,
      AutomaticRetry(policy: .linear(delay: 4), excluded: [.messageSend])
    )
    let live = try docsLiveCopy(of: pubnub.configuration, role: .open)
    let recorderMark = live.recorder.mark()
    let timetoken = docsSetUp("Time: the live copy with the automatic retry configuration") { done in
      live.pubnub.time { done($0) }
    }
    XCTAssertNotNil(timetoken)
    docsAssertRecorded("Time", in: live.recorder, since: recorderMark)
  }

  func test_ConfigPublishKeyNil_NilPublishKey_ReportsNoPublishKey() throws {
    // Act
    // snippet.config-publish-key-nil
    let config = PubNubConfiguration(
      publishKey: nil,
      subscribeKey: "demo",
      userId: "myUniqueUserId"
    )

    let pubnub = PubNub(
      configuration: config
    )
    // snippet.end

    // Assert
    XCTAssertNil(pubnub.configuration.publishKey)
    XCTAssertEqual(pubnub.configuration.subscribeKey, "demo")
    let live = try docsLiveCopy(of: config, role: .open)
    let recorderMark = live.recorder.mark()
    let timetoken = docsSetUp("Time: the live copy of the configuration without a publish key") { done in
      live.pubnub.time { done($0) }
    }
    XCTAssertNotNil(timetoken)
    docsAssertRecorded("Time", in: live.recorder, since: recorderMark)
  }

  func test_FilterExpression_SetExpression_ReportsFilterExpression() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub

    // Act
    // snippet.filter-expression
    pubnub.subscribeFilterExpression = "(senderID=='my_new_userId')"
    // snippet.end

    // Assert
    XCTAssertEqual(pubnub.subscribeFilterExpression, "(senderID=='my_new_userId')")
    XCTAssertEqual(pubnub.configuration.filterExpression, "(senderID=='my_new_userId')")
  }

  func test_ConfigReadOnly_CopiedConfiguration_ChangesUserIdOnlyInNewInstance() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub

    // Act
    // snippet.config-read-only
    // Accessing the current configuration
    var config = pubnub.configuration
    // Modifying user ID parameter
    config.userId = "my_new_userId"
    // Creating a new PubNub instance with the modified configuration
    let newPubNub = PubNub(configuration: config)
    // snippet.end

    // Assert
    XCTAssertEqual(newPubNub.configuration.userId, "my_new_userId")
    XCTAssertEqual(pubnub.configuration.userId, "docs-snippets-user")
  }

  /// Publishes `text` through the encrypting `live` client, then reads the channel's history until the message shows.
  /// Returns the stored message as the history decrypts it. The caller asserts its text.
  private func publishAndReadBack(_ text: String, through live: DocsClient, on channel: String) -> PubNubMessage? {
    let recorderMark = live.recorder.mark()
    let published = docsSetUp("Publish: encrypted message on \(channel)", retry: .nonIdempotent) { done in
      live.pubnub.publish(channel: channel, message: text) { done($0) }
    }
    XCTAssertNotNil(published)
    docsAssertRecorded("Publish", in: live.recorder, since: recorderMark)

    let history = docsEventually(
      "Configuration: \(channel) holds the decrypted message",
      read: { done in live.pubnub.fetchMessageHistory(for: [channel]) { done($0) } },
      accept: { response in
        (response.messagesByChannel[channel] ?? []).contains { $0.payload.codableValue.stringOptional == text }
      }
    )
    return history?.messagesByChannel[channel]?.first { $0.payload.codableValue.stringOptional == text }
  }
}

//
//  MiscDocsSnippetTests.swift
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

/// Live tests for the misc samples in `Snippets/Misc/misc.swift`.
///
/// The encryption samples are file-scope functions. Each test calls the sample function, then proves the same crypto
/// module round-trips a message, because the function keeps its values to itself.
/// The disconnect, reconnect and time samples are checked on the open keyset through the client the test builds.
final class MiscDocsSnippetTests: XCTestCase {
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
    let live = try docsLiveCopy(of: pubnub.configuration, role: .open)
    let timetoken = docsSetUp("Time: the live copy of the sample's configuration") { done in
      live.pubnub.time { done($0) }
    }
    XCTAssertNotNil(timetoken)
    docsAssertRecorded("Time", in: live.recorder)
  }

  func test_EncryptData_SampleFunction_RoundTripsMessage() throws {
    // Act
    try encryptDataExample()

    // Assert
    let module = CryptoModule.aesCbcCryptoModule(with: "Be7HHAmdGinTHPulC0aLIUHx7Bna10y2")
    let plaintext = Data("this is message".utf8)
    let ciphertext = try module.encrypt(data: plaintext).get()
    XCTAssertNotEqual(ciphertext, plaintext)
    XCTAssertEqual(try module.decrypt(data: ciphertext).get(), plaintext)
  }

  func test_DecryptData_SampleFunction_RoundTripsMessage() throws {
    // Act
    try decryptDataExample()

    // Assert
    let module = CryptoModule.aesCbcCryptoModule(with: "Be7HHAmdGinTHPulC0aLIUHx7Bna10y2")
    let plaintext = Data("this is message".utf8)
    let ciphertext = try module.encrypt(data: plaintext).get()
    XCTAssertNotEqual(ciphertext, plaintext)
    XCTAssertEqual(try module.decrypt(data: ciphertext).get(), plaintext)
  }

  func test_PubNubDisconnect_SubscribedClient_StopsConnectionAndKeepsChannels() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["misc-channel"])
    let disconnected = XCTestExpectation(description: "disconnected from misc-channel")
    disconnected.assertForOverFulfill = false
    let listener = StatusListener { status in
      if case .disconnected = status {
        disconnected.fulfill()
      }
    }
    pubnub.addStatusListener(listener)
    let subscription = pubnub.channel("misc-channel").subscription()
    subscription.subscribe()
    wait(for: [connected], timeout: 15)

    // Act
    // snippet.pubnub-disconnect
    // Stops the subscriptions in progress
    pubnub.disconnect()
    // snippet.end

    // Assert
    wait(for: [disconnected], timeout: 15)
    XCTAssertEqual(pubnub.connectionStatus, .disconnected)
    XCTAssertEqual(pubnub.subscribedChannels, ["misc-channel"])
  }

  func test_PubNubReconnect_DisconnectedClient_ResumesSubscribedChannels() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["misc-channel"])
    let disconnected = XCTestExpectation(description: "disconnected from misc-channel")
    disconnected.assertForOverFulfill = false
    let listener = StatusListener { status in
      if case .disconnected = status {
        disconnected.fulfill()
      }
    }
    pubnub.addStatusListener(listener)
    let subscription = pubnub.channel("misc-channel").subscription()
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    pubnub.disconnect()
    wait(for: [disconnected], timeout: 15)
    let reconnected = docsExpectConnected(pubnub, channels: ["misc-channel"])

    // Act
    // snippet.pubnub-reconnect
    // Reconnects to a stopped subscription with the previous subscribed channels and channel groups
    pubnub.reconnect()
    // snippet.end

    // Assert
    wait(for: [reconnected], timeout: 15)
    XCTAssertTrue(pubnub.connectionStatus.isConnected)
    XCTAssertEqual(pubnub.subscribedChannels, ["misc-channel"])
  }

  func test_Time_SampleCallback_PrintsServerTime() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let capture = docsCaptureStdout()

    // Act
    // snippet.time
    // Retrieves the current server time
    pubnub.time { result in
      switch result {
      case .success(let timetoken):
        print("Current server time: \(timetoken)")
      case .failure(let error):
        print("Failed to get server time: \(error)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "Current server time: ", in: capture)
    let text = capture.stop()
    docsAssertRecorded("Time", in: client.recorder)
    XCTAssertNotNil(
      text.range(of: "Current server time: [0-9]+", options: .regularExpression),
      "Misc: time did not print a timetoken. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_EncryptMessage_CipherKeyClient_PrintsCiphertextThatDecryptsToOriginal() throws {
    // Arrange
    let capture = docsCaptureStdout()

    // Act
    // snippet.encrypt-message
    // Create a client that encrypts messages with a cipher key
    let pubnub = PubNub(configuration: PubNubConfiguration(
      publishKey: "demo",
      subscribeKey: "demo",
      userId: "myUniqueUserId",
      cryptoModule: CryptoModule.aesCbcCryptoModule(with: "my_cipher_key")
    ))

    // Encrypt a message. The success value is Base64-encoded data
    switch pubnub.encrypt(message: "Hello, PubNub!") {
    case let .success(encryptedData):
      if let base64Text = String(data: encryptedData, encoding: .utf8) {
        print("Encrypted message: \(base64Text)")
      }
    case let .failure(error):
      print("Encryption failed with error: \(error.localizedDescription)")
    }
    // snippet.end

    // Assert
    let text = capture.stop()
    let prefix = "Encrypted message: "
    let line = try XCTUnwrap(text.split(separator: "\n").first { $0.hasPrefix(prefix) })
    XCTAssertFalse(
      text.contains("Hello, PubNub!"),
      "Misc: the printed text is not encrypted. Captured: \(DocsRedact.redact(text))"
    )
    let ciphertext = try XCTUnwrap(Data(base64Encoded: String(line.dropFirst(prefix.count))))
    let module = CryptoModule.aesCbcCryptoModule(with: "my_cipher_key")
    let plaintext = try module.decrypt(data: ciphertext).get()
    XCTAssertEqual(String(data: plaintext, encoding: .utf8), "Hello, PubNub!")
  }

  func test_DecryptMessage_EncryptedDataOfEncryptMessage_PrintsOriginalPlaintext() throws {
    // Arrange
    let encryptor = PubNub(
      configuration: PubNubConfiguration(
        publishKey: "demo",
        subscribeKey: "demo",
        userId: "myUniqueUserId",
        cryptoModule: CryptoModule.aesCbcCryptoModule(with: "my_cipher_key")
      )
    )
    let encryptedData = try encryptor.encrypt(message: "Hello, PubNub!").get()
    let capture = docsCaptureStdout()

    // Act
    // snippet.decrypt-message
    // Create a client with the cipher key that encrypted the message
    let pubnub = PubNub(configuration: PubNubConfiguration(
      publishKey: "demo",
      subscribeKey: "demo",
      userId: "myUniqueUserId",
      cryptoModule: CryptoModule.aesCbcCryptoModule(with: "my_cipher_key")
    ))

    // Decrypt the Base64-encoded data that encrypt(message:) returned
    switch pubnub.decrypt(data: encryptedData) {
    case let .success(message):
      print("Decrypted message: \(message)")
    case let .failure(error):
      print("Decryption failed with error: \(error.localizedDescription)")
    }
    // snippet.end

    // Assert
    let text = capture.stop()
    XCTAssertTrue(
      text.split(separator: "\n").contains("Decrypted message: Hello, PubNub!"),
      "Misc: the sample did not print the original plaintext. Captured: \(DocsRedact.redact(text))"
    )
  }
}

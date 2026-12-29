//
//  MiscDocsSnippetTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

// snippet.import
import PubNubSDK
import Foundation

// snippet.end
// lint: compile-only the sample's import, compiled with the test target

import XCTest

/// Live tests for the misc samples of the docs.
///
/// The encryption samples are file-scope functions. Each test calls the sample function, then proves the same crypto
/// module round-trips a message, because the function keeps its values to itself.
/// The disconnect, reconnect, reset connections, and time samples are checked on the open keyset through the client the test builds.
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
    let recorderMark = live.recorder.mark()
    let timetoken = docsSetUp("Time: the live copy of the sample's configuration") { done in
      live.pubnub.time { done($0) }
    }
    XCTAssertNotNil(timetoken)
    docsAssertRecorded("Time", in: live.recorder, since: recorderMark)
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

  func test_PubNubResetConnections_SubscribedClient_KeepsReceivingMessages() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["misc-channel"])
    let received = XCTestExpectation(description: "message received after the reset")
    let text = "reset-connections-\(UUID().uuidString)"
    let subscription = pubnub.channel("misc-channel").subscription()
    subscription.onMessage = { message in
      if message.payload.codableValue.stringOptional == text {
        received.fulfill()
      }
    }
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    let abandonedSession = try XCTUnwrap(pubnub.networkSession.session as? URLSession)

    // Act
    // snippet.pubnub-reset-connections
    // Abandons every open connection and continues on new ones, for example after the device's network has changed
    pubnub.resetConnections()
    // snippet.end

    // Assert
    pubnub.networkSession.sessionQueue.sync {}
    XCTAssertFalse(pubnub.networkSession.session as? URLSession === abandonedSession)
    let timetoken = docsSetUp("Publish: a message after the reset") { done in
      pubnub.publish(channel: "misc-channel", message: text) { done($0) }
    }
    XCTAssertNotNil(timetoken)
    wait(for: [received], timeout: 15)
    XCTAssertTrue(pubnub.connectionStatus.isConnected)
    XCTAssertEqual(pubnub.subscribedChannels, ["misc-channel"])
  }

  func test_Time_SampleCallback_PrintsServerTime() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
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
    docsAssertRecorded("Time", in: client.recorder, since: recorderMark)
    XCTAssertNotNil(
      text.range(of: "Current server time: [0-9]+", options: .regularExpression),
      "Misc: time did not print a timetoken. Captured: \(DocsRedact.redact(text))"
    )
  }
}

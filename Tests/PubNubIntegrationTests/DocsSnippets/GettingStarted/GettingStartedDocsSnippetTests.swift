//
//  GettingStartedDocsSnippetTests.swift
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

/// Live tests for the getting started samples of the docs.
///
/// The connection status sample only prints the state it receives, so the test subscribes on the open keyset and asserts
/// the printed status. The unsubscribe sample is asserted on the empty subscription state it leaves.
final class GettingStartedDocsSnippetTests: XCTestCase {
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

  func test_ConnectionStatus_Subscription_PrintsConnectedStatus() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let capture = docsCaptureStdout()
    let subscription = pubnub.channel("getting-started-channel").subscription()

    // Act
    // snippet.connection-status
    // Sets a callback to handle connection state changes
    pubnub.onConnectionStateChange = { newStatus in
      print("Connection status: \(newStatus)")
    }
    // snippet.end
    subscription.subscribe()

    // Assert
    docsWaitForPrint(containing: "Connection status: connected", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("Connection status: connected"),
      "the status callback did not print a connected status. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_UnsubscribeAll_ChannelAndGroupSubscribed_LeavesNothingSubscribed() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let connected = docsExpectConnected(
      pubnub,
      channels: ["getting-started-channel"],
      groups: ["getting-started-group"]
    )
    let subscriptionSet = pubnub.subscription(
      targets: [pubnub.channel("getting-started-channel"), pubnub.channelGroup("getting-started-group")]
    )
    subscriptionSet.subscribe()
    wait(for: [connected], timeout: 15)

    // Act
    // snippet.unsubscribe-all
    // Unsubscribes from all channels and channel groups
    pubnub.unsubscribeAll()
    // snippet.end

    // Assert
    XCTAssertTrue(
      docsWaitUntil("no subscription is left after unsubscribeAll") { pubnub.subscriptionCount == 0 },
      "subscriptions left after unsubscribeAll: \(pubnub.subscribedChannels) \(pubnub.subscribedChannelGroups)"
    )
    XCTAssertEqual(pubnub.subscribedChannels, [])
    XCTAssertEqual(pubnub.subscribedChannelGroups, [])
  }
}

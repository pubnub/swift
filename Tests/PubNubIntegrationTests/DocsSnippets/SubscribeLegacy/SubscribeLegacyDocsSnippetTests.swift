//
//  SubscribeLegacyDocsSnippetTests.swift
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

/// Live tests for the legacy subscribe samples of the docs.
///
/// Each sample subscribes and returns. Each test waits until the client reports the subscription, then asserts the
/// channels and channel groups the client is subscribed to.
final class SubscribeLegacyDocsSnippetTests: XCTestCase {
  /// Puts `my_channel` in each group, so the service knows the group before the test subscribes to it.
  /// The groups are removed in a cleanup registered before each add.
  private func seedGroups(_ pubnub: PubNub, _ groups: [String]) {
    for group in groups {
      docsCleanUpAfterTest("Subscribe: remove channel group \(group)") { done in
        pubnub.remove(channelGroup: group) { done($0) }
      }
      docsSetUp("Subscribe: add my_channel to \(group)", retry: .nonIdempotent) { done in
        pubnub.add(channels: ["my_channel"], to: group) { done($0) }
      }
    }
  }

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

  func test_Subscribe_OneChannel_SubscribesToChannel() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["my_channel"])

    // Act
    // snippet.subscribe
    pubnub.subscribe(to: ["my_channel"])
    // snippet.end

    // Assert
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(pubnub.subscribedChannels, ["my_channel"])
  }

  func test_Subscribe_ThreeChannels_SubscribesToEachChannel() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let channels = ["my_channel", "my_channel-2", "my_channel-3"]
    let connected = docsExpectConnected(pubnub, channels: channels)

    // Act
    // snippet.subscribe-multiple-channels
    pubnub.subscribe(to: ["my_channel", "my_channel-2", "my_channel-3"])
    // snippet.end

    // Assert
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(Set(pubnub.subscribedChannels), Set(channels))
  }

  func test_SubscribeWithPresence_OneChannel_SubscribesToChannelAndPresence() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["my_channel", "my_channel-pnpres"])

    // Act
    // snippet.subscribe-with-presence
    pubnub.subscribe(
      to: ["my_channel"],
      withPresence: true
    )
    // snippet.end

    // Assert
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(Set(pubnub.subscribedChannels), ["my_channel", "my_channel-pnpres"])
  }

  func test_SubscribeWildcard_WildcardChannel_SubscribesToPattern() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["a.b.*"])

    // Act
    // snippet.subscribe-wildcard
    pubnub.subscribe(to: ["a.b.*"])
    // snippet.end

    // Assert
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(pubnub.subscribedChannels, ["a.b.*"])
  }

  func test_SubscribeChannelGroup_OneGroup_SubscribesToChannelGroup() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    seedGroups(pubnub, ["my_group"])
    let connected = docsExpectConnected(pubnub, groups: ["my_group"])

    // Act
    // snippet.subscribe-channel-group
    pubnub.subscribe(
      to: [],
      and: ["my_group"]
    )
    // snippet.end

    // Assert
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(pubnub.subscribedChannelGroups, ["my_group"])
  }

  func test_SubscribeChannelGroupWithPresence_OneGroup_SubscribesToGroupAndPresence() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    seedGroups(pubnub, ["my_group"])
    let connected = docsExpectConnected(pubnub, groups: ["my_group", "my_group-pnpres"])

    // Act
    // snippet.subscribe-channel-group-presence
    pubnub.subscribe(
      to: [],
      and: ["my_group"],
      withPresence: true
    )
    // snippet.end

    // Assert
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(Set(pubnub.subscribedChannelGroups), ["my_group", "my_group-pnpres"])
  }

  func test_SubscribeChannelGroup_ThreeGroups_SubscribesToEachGroup() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let groups = ["my_group", "my_group-2", "my_group-3"]
    seedGroups(pubnub, groups)
    let connected = docsExpectConnected(pubnub, groups: groups)

    // Act
    // snippet.subscribe-multiple-channel-groups
    pubnub.subscribe(
      to: [],
      and: ["my_group", "my_group-2", "my_group-3"]
    )
    // snippet.end

    // Assert
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(Set(pubnub.subscribedChannelGroups), Set(groups))
  }

  func test_SubscribeChannelAndChannelGroup_OneEachKind_SubscribesToBoth() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["my_channel"], groups: ["my_group"])

    // Act
    // snippet.subscribe-channel-group-and-channel
    pubnub.subscribe(
      to: ["my_channel"],
      and: ["my_group"]
    )
    // snippet.end

    // Assert
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(pubnub.subscribedChannels, ["my_channel"])
    XCTAssertEqual(pubnub.subscribedChannelGroups, ["my_group"])
  }
}

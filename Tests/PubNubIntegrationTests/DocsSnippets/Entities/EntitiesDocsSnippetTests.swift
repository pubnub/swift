//
//  EntitiesDocsSnippetTests.swift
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

/// Live tests for the entity reference samples of the docs.
///
/// A reference sample only creates a handle, so it has no visible effect. Each test evaluates the same handle after
/// the sample, asserts the name or id the SDK gives it, and makes one live call with it: a subscription that must
/// connect, or a message that must reach the subscription. The handle is re-created because the sample does not keep it.
final class EntitiesDocsSnippetTests: XCTestCase {
  func test_ChannelEntity_ChannelName_ReferencesTheChannel() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub

    // Act
    // snippet.channel-entity
    // Create a Pub/Sub channel reference
    pubnub.channel("channelName")
    // snippet.end

    // Assert
    XCTAssertEqual(pubnub.channel("channelName").name, "channelName")
    let connected = docsExpectConnected(pubnub, channels: ["channelName"])
    let subscription = pubnub.channel("channelName").subscription()
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(pubnub.subscribedChannels, ["channelName"])
  }

  func test_ChannelGroupEntity_ChannelGroupName_ReferencesTheChannelGroup() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("Entities: remove channel group channelGroupName") { done in
      pubnub.remove(channelGroup: "channelGroupName") { done($0) }
    }
    docsSetUp("Entities: add channelName to channelGroupName", retry: .nonIdempotent) { done in
      pubnub.add(channels: ["channelName"], to: "channelGroupName") { done($0) }
    }
    // Act
    // snippet.channel-group-entity
    // Create a Pub/Sub channel group reference
    pubnub.channelGroup("channelGroupName")
    // snippet.end

    // Assert
    XCTAssertEqual(pubnub.channelGroup("channelGroupName").name, "channelGroupName")
    let connected = docsExpectConnected(pubnub, groups: ["channelGroupName"])
    let received = XCTestExpectation(description: "message from channelName reaches the group subscription")
    received.assertForOverFulfill = false
    var payload: String?
    let subscription = pubnub.channelGroup("channelGroupName").subscription()
    subscription.onMessage = { message in
      payload = message.payload.codableValue.stringOptional
      received.fulfill()
    }
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    docsSetUp("Entities: publish to channelName", retry: .nonIdempotent) { done in
      pubnub.publish(channel: "channelName", message: "docs-snippets-group") { done($0) }
    }
    wait(for: [received], timeout: 15)
    XCTAssertEqual(payload, "docs-snippets-group")
  }

  func test_ChannelMetadataEntity_ChannelMetadataId_ReferencesTheMetadata() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub

    // Act
    // snippet.channel-metadata-entity
    // Create an App Context channel metadata reference
    pubnub.channelMetadata("channelMetadataId")
    // snippet.end

    // Assert
    XCTAssertEqual(pubnub.channelMetadata("channelMetadataId").id, "channelMetadataId")
    let connected = docsExpectConnected(pubnub, channels: ["channelMetadataId"])
    let subscription = pubnub.channelMetadata("channelMetadataId").subscription()
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(pubnub.subscribedChannels, ["channelMetadataId"])
  }

  func test_UserMetadataEntity_UserMetadataId_ReferencesTheMetadata() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub

    // Act
    // snippet.user-metadata-entity
    // Create an App Context user metadata reference
    pubnub.userMetadata("userMetadataId")
    // snippet.end

    // Assert
    XCTAssertEqual(pubnub.userMetadata("userMetadataId").id, "userMetadataId")
    let connected = docsExpectConnected(pubnub, channels: ["userMetadataId"])
    let subscription = pubnub.userMetadata("userMetadataId").subscription()
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(pubnub.subscribedChannels, ["userMetadataId"])
  }

  func test_DataSyncUserEntity_PlayerId_ReferencesTheDataSyncUser() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub

    // Act
    // snippet.data-sync-user-entity
    // Create a Data Sync user reference
    pubnub.dataSyncUser("player-1")
    // snippet.end

    // Assert
    XCTAssertEqual(pubnub.dataSyncUser("player-1").id, "player-1")
    let connected = docsExpectConnected(pubnub, channels: ["player-1"])
    let subscription = pubnub.dataSyncUser("player-1").subscription()
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(pubnub.subscribedChannels, ["player-1"])
  }

  func test_DataSyncChannelEntity_TeamId_ReferencesTheDataSyncChannel() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub

    // Act
    // snippet.data-sync-channel-entity
    // Create a Data Sync channel reference
    pubnub.dataSyncChannel("team-1")
    // snippet.end

    // Assert
    XCTAssertEqual(pubnub.dataSyncChannel("team-1").id, "team-1")
    let connected = docsExpectConnected(pubnub, channels: ["team-1"])
    let subscription = pubnub.dataSyncChannel("team-1").subscription()
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(pubnub.subscribedChannels, ["team-1"])
  }

  func test_DataSyncEntity_MatchId_ReferencesTheDataSyncEntity() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub

    // Act
    // snippet.data-sync-entity
    // Create a Data Sync custom entity reference
    pubnub.dataSyncEntity("match-1")
    // snippet.end

    // Assert
    XCTAssertEqual(pubnub.dataSyncEntity("match-1").id, "match-1")
    let connected = docsExpectConnected(pubnub, channels: ["match-1"])
    let subscription = pubnub.dataSyncEntity("match-1").subscription()
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(pubnub.subscribedChannels, ["match-1"])
  }

  func test_DataSyncProjectionSubscription_StatsProjection_SubscribesToProjectionChannel() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["__stats__match-1"])

    // Act
    // snippet.data-sync-projection-subscription
    // Subscribe to a custom projection of a Data Sync entity
    pubnub.dataSyncEntity("match-1").subscription(projection: "stats")
    // snippet.end

    // Assert
    let subscription = pubnub.dataSyncEntity("match-1").subscription(projection: "stats")
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(pubnub.subscribedChannels, ["__stats__match-1"])
  }
}

//
//  ListenersLegacyDocsSnippetTests.swift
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

// swiftlint:disable line_length
// The listener and unsubscribe samples of the docs are long print blocks.
// Their visible text stays byte-identical, so the long lines of the samples cannot be wrapped.

/// Live tests for the listener and unsubscribe samples of the docs.
///
/// Listener samples print what the listener receives. Each test publishes or subscribes from outside the markers,
/// captures what the sample prints, and asserts it. Unsubscribe samples are read back through `subscribedChannels`.
final class ListenersLegacyDocsSnippetTests: XCTestCase {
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

  // The batch sample is one switch over every event type, so the method exceeds the complexity limit.
  // swiftlint:disable:next cyclomatic_complexity
  func test_SubscriptionListener_MessageAndStatus_PrintsStatusMessageAndBatch() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let capture = docsCaptureStdout()
    docsCleanUpAfterTest("Publish: message history of my_channel") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }
    let connected = docsExpectConnected(pubnub, channels: ["my_channel"])

    // Act
    // snippet.subscription-listener
    // Create a new listener instance
    let listener = SubscriptionListener()

    // snippet.end
    // snippet.did-receive-subscription
    // Add listener event callbacks
    listener.didReceiveSubscription = { event in
      switch event {
      case let .messageReceived(message):
        print("Message Received: \(message) Publisher: \(message.publisher ?? "defaultUUID")")
      case let .presenceChanged(presence):
        print("Presence Received: \(presence)")
      default:
        break
      }
    }

    // snippet.end
    // snippet.did-receive-status
    // Connection status changes and subscription errors are delivered through `didReceiveStatus`
    listener.didReceiveStatus = { statusEvent in
      switch statusEvent {
      case let .success(status):
        print("Status Received: \(status)")
      case let .failure(error):
        print("Subscription Error \(error)")
      }
    }

    // snippet.end
    // snippet.add-listener
    // Add a listener to enable the receiving of subscription events.
    // Ensure that you call `pubnub.add(listener)` before subscribing to channels or channel groups
    pubnub.add(listener)
    // snippet.end
    // snippet.did-receive-batch-subscription
    listener.didReceiveBatchSubscription = { events in
      for event in events {
        switch event {
        case .messageReceived(let message):
          print("The \(message.channel) channel received a message at \(message.published).")
          print("The channel group or wildcard subscription match (if exists): \(String(describing: message.subscription)).")
          print("Message payload: \(message.payload). Sent by: \(message.publisher ?? "unknown").")

        case .signalReceived(let signal):
          print("The \(signal.channel) channel received a signal at \(signal.published).")
          print("The channel group or wildcard subscription match (if exists): \(String(describing: signal.subscription)).")
          print("Signal payload: \(signal.payload). Sent by: \(signal.publisher ?? "unknown").")

        case .presenceChanged(let presenceChange):
          print("Presence updated for channel \(presenceChange.channel)")
          print("Channel occupancy \(presenceChange.occupancy)")

          for action in presenceChange.actions {
            switch action {
            case let .join(uuids):
              print("Occupants joined at \(presenceChange.timetoken): \(uuids).")
            case let .leave(uuids):
              print("Occupants left at \(presenceChange.timetoken): \(uuids).")
            case let .timeout(uuids):
              print("Occupants timed-out at \(presenceChange.timetoken): \(uuids).")
            case let .stateChange(uuid, state):
              print("\(uuid) updated state to \(state) at \(presenceChange.timetoken).")
            }
          }

        case .appContextChanged(let appContextEvent):
          switch appContextEvent {
          case .userMetadataSet(let userMetadataChange):
            print("User metadata changes detected for \(userMetadataChange.metadataId) at \(userMetadataChange.updated).")
            print("All changes made to the object: \(userMetadataChange.changes)")
            print("To apply these changes, fetch the relevant object and call `userMetadataChange.apply(to: otherUserMetadata)`.")
          case .userMetadataRemoved(let metadataId):
            print("Metadata for User \(metadataId) has been removed.")
          case .channelMetadataSet(let channelMetadata):
            print("Channel metadata changes detected for \(channelMetadata.metadataId) at \(channelMetadata.updated).")
            print("All changes made to the object: \(channelMetadata.changes)")
            print("To apply these changes, fetch the relevant object and call `channelMetadata.apply(to: otherChannelMetadata)`.")
          case .channelMetadataRemoved(let metadataId):
            print("Metadata for channel \(metadataId) has been removed.")
          case .membershipMetadataSet(let membership):
            print("Membership established between User \(membership.userMetadataId) and channel \(membership.channelMetadataId).")
          case .membershipMetadataRemoved(let membership):
            print("Membership removed between User \(membership.userMetadataId) and channel \(membership.channelMetadataId).")
          }

        case .messageActionChanged(let messageActionEvent):
          switch messageActionEvent {
          case .added(let messageAction):
            print("Message action added in \(messageAction.channel) channel at message timetoken \(messageAction.messageTimetoken).")
            print("Action created at \(messageAction.actionTimetoken) with type \(messageAction.actionType) and value \(messageAction.actionValue).")
          case .removed(let messageAction):
            print("The \(messageAction.channel) channel received a message at \(messageAction.messageTimetoken)")
            print("A message reaction with the timetoken of \(messageAction.actionTimetoken) has been removed")
          }

        case .fileChanged(let fileEvent):
          switch fileEvent {
          case .uploaded(let file):
            print("A file was uploaded: \(file)")
          }

        case .dataSyncChanged(let dataSyncEvent):
          print("Received on \(dataSyncEvent.channel) at \(dataSyncEvent.timetoken)")

          // Create and update changes can be read two ways: switch on `object` to handle each type
          // separately, or read `entity` / `relationship` to handle every type the same way
          switch dataSyncEvent.change {
          case let .entityCreated(entityEvent):
            switch entityEvent.object {
            case let .user(user):
              print("User \(user.id) was created.")
            case let .channel(channel):
              print("Channel \(channel.id) was created.")
            case let .custom(entity):
              print("Entity \(entity.id) of class \(entity.className) was created.")
            }
          case let .entityUpdated(entityEvent):
            let entity = entityEvent.entity
            print("Entity \(entity.id) was updated.")
            print("Entity kind: \(entityEvent.kind)")
          case let .entityDeleted(entityEvent):
            let removedEntity = entityEvent.removed
            print("Entity \(removedEntity.id) was deleted.")
            print("Entity kind: \(entityEvent.kind)")
          case let .relationshipCreated(relationshipEvent):
            switch relationshipEvent.object {
            case let .membership(membership):
              print("User \(membership.userId) joined channel \(membership.channelId).")
            case let .custom(relationship):
              print("Relationship \(relationship.id) of class \(relationship.className) was created.")
            }
          case let .relationshipUpdated(relationshipEvent):
            let relationship = relationshipEvent.relationship
            print("Relationship \(relationship.id) was updated.")
            print("Relationship kind: \(relationshipEvent.kind)")
          case let .relationshipDeleted(relationshipEvent):
            let removedRelationship = relationshipEvent.removed
            print("Relationship \(removedRelationship.id) was deleted.")
            // Sides A and B are the two participants; for a membership, A is the channel and B the user
            print("Relationship between \(removedRelationship.entityAId) and \(removedRelationship.entityBId) was removed.")
            print("Relationship kind: \(relationshipEvent.kind)")
          case let .unknown(unknownEvent):
            // An object type or action this SDK version doesn't recognize
            print("Unrecognized \(unknownEvent.type) change: \(unknownEvent.event)")
          }
        }
      }
    }
    // snippet.end
    pubnub.subscribe(to: ["my_channel"])
    wait(for: [connected], timeout: 15)
    docsWaitForPrint(containing: "Status Received:", in: capture)
    docsSetUp("Listeners: publish to my_channel", retry: .nonIdempotent) { done in
      pubnub.publish(channel: "my_channel", message: "docs-snippets-listener") { done($0) }
    }
    docsWaitForPrint(containing: "Sent by: docs-snippets-user.", in: capture)
    let text = capture.stop()

    // Assert
    XCTAssertTrue(text.contains("Status Received:"), "did-receive-status did not print. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(
      text.contains("Message Received: ") && text.contains("Publisher: docs-snippets-user"),
      "did-receive-subscription did not print the message. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("The my_channel channel received a message at"),
      "did-receive-batch-subscription did not print the message. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("Sent by: docs-snippets-user."),
      "did-receive-batch-subscription did not print the publisher. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_DidReceiveSubscription_ReplacedHandler_ReceivesPublishedMessage() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let listener = SubscriptionListener()
    let connected = docsExpectConnected(pubnub, channels: ["my_channel"])
    docsCleanUpAfterTest("Publish: message history of my_channel") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }

    // Act
    // snippet.did-receive-subscription-2
    listener.didReceiveSubscription = { event in
      switch event {
        // Same content as the above example
      default:
        break
      }
    }
    // snippet.end
    // Keeps the sample's handler and calls it first, so the test sees each event the sample's handler receives.
    let sampleHandler = listener.didReceiveSubscription
    let received = XCTestExpectation(description: "the sample's handler received the published message")
    received.assertForOverFulfill = false
    listener.didReceiveSubscription = { event in
      sampleHandler?(event)
      received.fulfill()
    }
    pubnub.add(listener)
    pubnub.subscribe(to: ["my_channel"])
    wait(for: [connected], timeout: 15)
    docsSetUp("Listeners: publish to my_channel for the replaced handler", retry: .nonIdempotent) { done in
      pubnub.publish(channel: "my_channel", message: "docs-snippets-handler") { done($0) }
    }

    // Assert
    wait(for: [received], timeout: 15)
    XCTAssertEqual(pubnub.subscribedChannels, ["my_channel"])
  }

  func test_Unsubscribe_OneChannel_RemovesTheChannel() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["my_channel"])
    pubnub.subscribe(to: ["my_channel"])
    wait(for: [connected], timeout: 15)

    // Act
    // snippet.unsubscribe
    pubnub.unsubscribe(from: ["my_channel"])
    // snippet.end

    // Assert
    let remaining = docsEventually(
      "Unsubscribe: my_channel leaves the subscribed channels",
      read: { done in done(.success(pubnub.subscribedChannels)) },
      accept: { $0.isEmpty }
    )
    XCTAssertEqual(remaining, [])
  }

  func test_Unsubscribe_ThreeChannels_RemovesEachChannel() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let channels = ["my_channel", "my_channel-2", "my_channel-3"]
    let connected = docsExpectConnected(pubnub, channels: channels)
    pubnub.subscribe(to: channels)
    wait(for: [connected], timeout: 15)

    // Act
    // snippet.unsubscribe-multiple-channels
    pubnub.unsubscribe(from: ["my_channel", "my_channel-2", "my_channel-3"])
    // snippet.end

    // Assert
    let remaining = docsEventually(
      "Unsubscribe: three channels leave the subscribed channels",
      read: { done in done(.success(pubnub.subscribedChannels)) },
      accept: { $0.isEmpty }
    )
    XCTAssertEqual(remaining, [])
  }

  func test_UnsubscribeChannelGroups_ThreeGroups_RemovesEachGroup() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let groups = ["my_channel", "my_channel-2", "my_channel-3"]
    seedGroups(pubnub, groups)
    let connected = docsExpectConnected(pubnub, groups: groups)
    pubnub.subscribe(to: [], and: groups)
    wait(for: [connected], timeout: 15)

    // Act
    // snippet.unsubscribe-multiple-channel-groups
    pubnub.unsubscribe(
      from: [],
      and: ["my_channel", "my_channel-2", "my_channel-3"]
    )
    // snippet.end

    // Assert
    let remaining = docsEventually(
      "Unsubscribe: three channel groups leave the subscribed groups",
      read: { done in done(.success(pubnub.subscribedChannelGroups)) },
      accept: { $0.isEmpty }
    )
    XCTAssertEqual(remaining, [])
  }

  func test_UnsubscribeAll_ChannelsAndGroups_LeavesNothingSubscribed() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["my_channel"], groups: ["my_group"])
    pubnub.subscribe(to: ["my_channel"], and: ["my_group"])
    wait(for: [connected], timeout: 15)

    // Act
    // snippet.unsubscribe-all
    pubnub.unsubscribeAll()
    // snippet.end

    // Assert
    let remaining = docsEventually(
      "Unsubscribe all: no channel or channel group stays subscribed",
      read: { done in done(.success(pubnub.subscribedChannels + pubnub.subscribedChannelGroups)) },
      accept: { $0.isEmpty }
    )
    XCTAssertEqual(remaining, [])
  }
}

// swiftlint:enable line_length

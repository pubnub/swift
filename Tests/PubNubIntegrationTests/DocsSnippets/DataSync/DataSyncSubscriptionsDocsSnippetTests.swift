//
//  DataSyncSubscriptionsDocsSnippetTests.swift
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

/// Live tests for the Data Sync subscription samples of the docs.
///
/// An entity's base channel is its id. A projection channel is `__<projection>__<id>`, derived in
/// `Sources/PubNub/Subscribe/API/EntityHandles.swift` (`makeProjectionSubscription`). The samples only
/// subscribe and print, so each test checks the derived channel names it subscribed to and, where the sample prints
/// an event, triggers one from outside the markers and asserts the printed line.
final class DataSyncSubscriptionsDocsSnippetTests: XCTestCase {
  func test_DataSyncSubscription_MatchStatsProjection_SubscribesToProjectionChannel() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["__stats__match-1"])

    // Act
    // snippet.data-sync-subscription
    // Create a subscription for a custom projection of a Data Sync entity
    let dataSyncSubscription = pubnub
      .dataSyncEntity("match-1")
      .subscription(projection: "stats")

    // snippet.end

    // The sample creates the subscription without subscribing to it, so the test subscribes to read the channel it derives
    dataSyncSubscription.subscribe()

    // Assert
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(Set(pubnub.subscribedChannels), ["__stats__match-1"])
  }

  func test_DataSyncEntitySubscription_ProductSneakerEntity_PrintsEntityEvent() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    let connected = docsExpectConnected(pubnub, channels: ["product-sneaker-42"])
    let capture = docsCaptureStdout()

    // Act
    // snippet.data-sync-entity-subscription
    // Subscribe to the entity's own ID channel and receive its Data Sync events
    let entitySubscription = pubnub
      .dataSyncEntity("product-sneaker-42")
      .subscription()

    entitySubscription.onDataSync = { dataSyncEvent in
      print("Received on \(dataSyncEvent.channel): \(dataSyncEvent.change)")
    }

    entitySubscription.subscribe()

    // snippet.end

    // Trigger: create the entity, so its own ID channel carries an event
    wait(for: [connected], timeout: 15)
    seedCourse(arranger.pubnub, id: "product-sneaker-42")

    // Assert
    docsWaitForPrint(containing: "Received on product-sneaker-42:", in: capture)
    let text = capture.stop()
    XCTAssertEqual(Set(pubnub.subscribedChannels), ["product-sneaker-42"])
    XCTAssertTrue(
      text.contains("Received on product-sneaker-42:"),
      "data-sync-entity-subscription did not print the entity event. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_DataSyncProjectionChannels_BaseAndStatsOfCourse_SubscribesToBothChannels() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["course-swift-basics", "__stats__course-swift-basics"])

    // Act
    // snippet.data-sync-projection-channels
    // Subscribe to the base projection and to a named projection of the same entity
    let baseProjectionSubscription = pubnub
      .dataSyncEntity("course-swift-basics")
      .subscription()

    let statsProjectionSubscription = pubnub
      .dataSyncEntity("course-swift-basics")
      .subscription(projection: "stats")

    baseProjectionSubscription.subscribe()
    statsProjectionSubscription.subscribe()

    // snippet.end

    // Assert
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(Set(pubnub.subscribedChannels), ["course-swift-basics", "__stats__course-swift-basics"])
  }

  // The on-data-sync sample switches over every Data Sync change, which scores above the complexity limit.
  // swiftlint:disable:next cyclomatic_complexity
  func test_OnDataSync_MatchStatsCreated_PrintsEntityCreated() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    let dataSyncSubscription = pubnub.dataSyncEntity("match-1").subscription(projection: "stats")
    let connected = docsExpectConnected(pubnub, channels: ["__stats__match-1"])
    let capture = docsCaptureStdout()

    // Act
    // snippet.on-data-sync
    // Add a listener to receive Data Sync entity and relationship events
    dataSyncSubscription.onDataSync = { dataSyncEvent in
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
    // snippet.end

    // The sample sets the listener without subscribing, so the test subscribes after it
    dataSyncSubscription.subscribe()
    wait(for: [connected], timeout: 15)

    // Trigger: create a course entity with the subscribed id, on the stats projection channel
    seedCourse(arranger.pubnub, id: "match-1")

    // Assert
    docsWaitForPrint(containing: "Entity match-1 of class course was created.", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("Received on __stats__match-1 at"),
      "on-data-sync did not print the projection channel. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("Entity match-1 of class course was created."),
      "on-data-sync did not print the created entity. Captured: \(DocsRedact.redact(text))"
    )
  }

  /// The trigger of an event test: a `course` entity with `id`, removed when the test ends.
  /// The cleanup is registered before the create, so a failed create still cleans up.
  private func seedCourse(_ arranger: PubNub, id: String) {
    docsCleanUpAfterTest("DataSync: remove entity \(id)") { done in
      arranger.dataSync.removeEntity(id: id) { done($0.map { _ in () }) }
    }
    docsSetUp("DataSync: create course \(id)", retry: .create(recover: { done in
      arranger.dataSync.getEntity(id: id) { done($0) }
    })) { done in
      arranger.dataSync.createEntity(
        className: "course",
        classVersion: 1,
        id: id,
        status: "draft",
        payload: CourseDetails(title: "Stats Course", lessonCount: 10, isPublished: true, summary: nil)
      ) { done($0) }
    }
  }
}

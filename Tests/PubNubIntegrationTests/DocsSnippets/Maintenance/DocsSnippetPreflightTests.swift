//
//  DocsSnippetPreflightTests.swift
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

/// Checks, before a live docs run, that each keyset has the features the docs samples need.
///
/// Every probe uses run-unique names and registers its cleanup before it creates anything. A failure names the
/// keyset feature that is missing, so a keyset configuration problem stops the run before any sample runs.
final class DocsSnippetPreflightTests: XCTestCase {
  // MARK: - Open keyset

  func test_MessagePersistence_PublishedMessage_IsFoundInHistory() throws {
    // Arrange
    let client = try docsClient(.open)
    let channel = preflightName()
    docsCleanUpAfterTest("Message Persistence: history of \(channel)") { done in
      client.pubnub.deleteMessageHistory(from: channel) { done($0) }
    }

    // Act
    let timetoken = try XCTUnwrap(docsSetUp("Message Persistence: publish to \(channel)", retry: .nonIdempotent) { done in
      client.pubnub.publish(channel: channel, message: "preflight", shouldStore: true) { done($0) }
    })

    // Assert
    _ = docsEventually(
      "Message Persistence: history of \(channel) holds the published message",
      read: { done in client.pubnub.fetchMessageHistory(for: [channel]) { done($0) } },
      accept: { history in
        history.messagesByChannel[channel]?.contains(where: { $0.published == timetoken }) ?? false
      }
    )
  }

  func test_DeleteFromHistory_HistoryOfChannel_DeleteSucceeds() throws {
    // Arrange
    let client = try docsClient(.open)
    let channel = preflightName()
    docsCleanUpAfterTest("Delete-From-History: history of \(channel)") { done in
      client.pubnub.deleteMessageHistory(from: channel) { done($0) }
    }
    docsSetUp("Delete-From-History: publish to \(channel)", retry: .nonIdempotent) { done in
      client.pubnub.publish(channel: channel, message: "preflight", shouldStore: true) { done($0) }
    }

    // Act
    let deleted: Void? = docsSetUp("Delete-From-History: delete history of \(channel)") { done in
      client.pubnub.deleteMessageHistory(from: channel) { done($0) }
    }

    // Assert
    XCTAssertNotNil(deleted, "Delete-From-History: the delete of \(channel) did not succeed")
  }

  func test_Presence_SubscribedClient_IsListedByHereNow() throws {
    // Arrange
    let userId = preflightName()
    let client = try docsClient(.open, userId: userId)
    let channel = preflightName()
    let connected = docsExpectConnected(client.pubnub, channels: [channel])
    let subscription = client.pubnub.channel(channel).subscription(options: ReceivePresenceEvents())
    docsCleanUpAfterTest("Presence: unsubscribe \(channel)") { done in
      subscription.unsubscribe()
      done(.success(()))
    }
    subscription.subscribe()
    preflightWait(connected, feature: "Presence")

    // Act
    let listed = docsEventually(
      "Presence: hereNow on \(channel) lists the subscribed client",
      read: { done in client.pubnub.hereNow(on: [channel]) { done($0) } },
      accept: { presence in presence[channel]?.occupants.contains(userId) ?? false }
    )

    // Assert
    XCTAssertNotNil(listed, "Presence: the subscribed client is not in hereNow of \(channel)")
  }

  func test_MobilePush_APNs2DeviceOnChannel_AddsListsAndRemoves() throws {
    // Arrange
    let client = try docsClient(.open)
    let channel = preflightName()
    let topic = "com.pubnub.docs.preflight"
    let token = try XCTUnwrap(Data(hexEncodedString: "0000000000000000000000000000000000000000000000000000000000000001"))
    docsCleanUpAfterTest("Mobile Push: remove all registrations of the preflight device") { done in
      client.pubnub.removeAllAPNSPushDevice(for: token, on: topic) { done($0) }
    }

    // Act
    let added = docsSetUp("Mobile Push: add \(channel) to the device", retry: .nonIdempotent) { done in
      client.pubnub.addAPNSDevicesOnChannels([channel], device: token, on: topic) { done($0) }
    }
    let listed = docsEventually(
      "Mobile Push: the device lists \(channel)",
      read: { done in client.pubnub.listAPNSPushChannelRegistrations(for: token, on: topic) { done($0) } },
      accept: { $0.contains(channel) }
    )
    let removed = docsSetUp("Mobile Push: remove \(channel) from the device") { done in
      client.pubnub.removeAPNSDevicesOnChannels([channel], device: token, on: topic) { done($0) }
    }

    // Assert
    XCTAssertEqual(added, [channel], "Mobile Push: the device was not added to \(channel)")
    XCTAssertNotNil(listed, "Mobile Push: the device does not list \(channel) after the add")
    XCTAssertEqual(removed, [channel], "Mobile Push: \(channel) was not removed from the device")
  }

  func test_AppContext_UserMetadata_SetsAndRemoves() throws {
    // Arrange
    let client = try docsClient(.open)
    let userId = preflightName()
    docsCleanUpAfterTest("App Context: remove user metadata \(userId)") { done in
      client.pubnub.removeUserMetadata(userId) { done($0) }
    }

    // Act
    let saved = docsSetUp("App Context: set user metadata \(userId)", retry: .create(recover: { done in
      client.pubnub.fetchUserMetadata(userId) { done($0) }
    })) { done in
      client.pubnub.setUserMetadata(PubNubUserMetadataBase(metadataId: userId, name: "Docs preflight")) { done($0) }
    }
    let removed = docsSetUp("App Context: remove user metadata \(userId)") { done in
      client.pubnub.removeUserMetadata(userId) { done($0) }
    }

    // Assert
    XCTAssertEqual(saved?.metadataId, userId, "App Context: the set did not return \(userId)")
    XCTAssertEqual(removed, userId, "App Context: the remove did not return \(userId)")
  }

  func test_StreamControllerWildcard_MessageOnMatchingChannel_IsReceived() throws {
    // Arrange
    let client = try docsClient(.open)
    let base = preflightName()
    let wildcard = "\(base).*"
    let target = "\(base).a"
    let received = XCTestExpectation(description: "Stream Controller: message on \(target)")
    received.assertForOverFulfill = false
    let connected = docsExpectConnected(client.pubnub, channels: [wildcard])
    let subscription = client.pubnub.channel(wildcard).subscription()
    subscription.onMessage = { message in
      if message.channel == target {
        received.fulfill()
      }
    }
    docsCleanUpAfterTest("Stream Controller: unsubscribe \(wildcard)") { done in
      subscription.unsubscribe()
      done(.success(()))
    }
    subscription.subscribe()
    preflightWait(connected, feature: "Stream Controller")

    // Act
    docsSetUp("Stream Controller: publish to \(target)", retry: .nonIdempotent) { done in
      client.pubnub.publish(channel: target, message: "preflight") { done($0) }
    }

    // Assert
    preflightWait(received, feature: "Stream Controller")
  }

  // MARK: - Files on the open keyset

  func test_Files_SendListDelete_OnChannel() throws {
    // Arrange
    let client = try docsClient(.open)
    let channel = preflightName()
    let remoteFilename = "preflight.txt"
    var sent: PubNubFile?
    docsCleanUpAfterTest("Files: remove the preflight file from \(channel)") { done in
      guard let file = sent else {
        done(.success(()))
        return
      }
      client.pubnub.remove(fileId: file.fileId, filename: file.filename, channel: channel) { done($0.map { _ in () }) }
    }

    // Act
    let upload = try XCTUnwrap(docsSetUp("Files: send \(remoteFilename) to \(channel)", retry: .nonIdempotent) { done in
      client.pubnub.send(
        .data(Data("preflight".utf8), contentType: "text/plain"),
        channel: channel,
        remoteFilename: remoteFilename
      ) { done($0) }
    })
    let file = upload.file
    sent = file
    let listed = docsEventually(
      "Files: list of \(channel) holds the uploaded file",
      read: { done in client.pubnub.listFiles(channel: channel) { done($0) } },
      accept: { listing in listing.files.contains { $0.fileId == file.fileId } }
    )
    let removed = docsSetUp("Files: remove \(remoteFilename) from \(channel)") { done in
      client.pubnub.remove(fileId: file.fileId, filename: file.filename, channel: channel) { done($0) }
    }
    if removed != nil {
      sent = nil
    }

    // Assert
    XCTAssertNotNil(listed, "Files: \(channel) does not list the uploaded file")
    XCTAssertEqual(removed?.fileId, file.fileId, "Files: the remove of \(remoteFilename) from \(channel) did not succeed")
  }

  // MARK: - Access Manager keyset

  func test_AccessManager_PublishWithoutToken_IsRefusedAsForbidden() throws {
    // Arrange
    let keys = try DocsEnvironment.keys(for: .pam)
    let pubnub = PubNub(
      configuration: PubNubConfiguration(
        publishKey: keys.publishKey,
        subscribeKey: keys.subscribeKey,
        userId: preflightName(),
        origin: keys.origin
      )
    )
    let channel = preflightName()
    let refused = XCTestExpectation(description: "Access Manager: publish without a token answered")

    // Act
    pubnub.publish(channel: channel, message: "preflight") { result in
      switch result {
      case .success:
        XCTFail("Access Manager: a publish without a token was allowed, so the keyset does not enforce Access Manager")
      case let .failure(error):
        XCTAssertEqual(error.pubNubError?.reason, .forbidden, "Access Manager: a publish without a token was not forbidden")
      }
      refused.fulfill()
    }

    // Assert
    preflightWait(refused, feature: "Access Manager")
  }

  func test_AccessManager_PublishWithFullAccessToken_IsAllowed() throws {
    // Arrange
    let client = try docsClient(.pam)
    let channel = preflightName()
    docsCleanUpAfterTest("Access Manager: history of \(channel)") { done in
      client.pubnub.deleteMessageHistory(from: channel) { done($0) }
    }

    // Act
    let timetoken = docsSetUp("Access Manager: publish to \(channel) with a full-access token", retry: .nonIdempotent) { done in
      client.pubnub.publish(channel: channel, message: "preflight") { done($0) }
    }

    // Assert
    XCTAssertNotNil(timetoken, "Access Manager: the full-access token was not allowed to publish to \(channel)")
  }

  // MARK: - DataSync keyset

  func test_DataSyncEntity_CreateGetUpdateRemove_DeliversUpdateEvent() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let id = preflightName()
    let updated = XCTestExpectation(description: "DataSync: update event for \(id)")
    updated.assertForOverFulfill = false
    let connected = docsExpectConnected(client.pubnub, channels: [id])
    let subscription = client.pubnub.dataSyncEntity(id).subscription()
    subscription.onDataSync = { event in
      guard case let .entityUpdated(entityEvent) = event.change, entityEvent.entity.id == id else {
        return
      }
      updated.fulfill()
    }
    docsCleanUpAfterTest("DataSync: unsubscribe and remove course \(id)") { done in
      subscription.unsubscribe()
      client.pubnub.dataSync.removeEntity(id: id) { done($0) }
    }
    let payload = PreflightCourse(title: "Preflight", lessonCount: 3, isPublished: false)
    let created = docsSetUp("DataSync: create course \(id)", retry: .create(recover: { done in
      client.pubnub.dataSync.getEntity(id: id) { done($0) }
    })) { done in
      client.pubnub.dataSync.createEntity(className: "course", classVersion: 1, id: id, status: "draft", payload: payload) {
        done($0)
      }
    }
    XCTAssertEqual(created?.id, id, "DataSync: the create did not return \(id)")

    // Act
    let fetched = docsEventually(
      "DataSync: get course \(id)",
      read: { done in client.pubnub.dataSync.getEntity(id: id) { done($0) } },
      accept: { $0.id == id && $0.className == "course" && $0.classVersion == 1 }
    )
    subscription.subscribe()
    preflightWait(connected, feature: "DataSync")
    docsSetUp("DataSync: update course \(id)", retry: .nonIdempotent) { done in
      client.pubnub.dataSync.updateEntity(
        id: id,
        operations: [.replace(path: "/payload/isPublished", value: true)]
      ) { done($0) }
    }
    preflightWait(updated, feature: "DataSync")

    // Assert
    let details = try XCTUnwrap(fetched?.payload).decode(PreflightCourse.self)
    XCTAssertEqual(details.title, "Preflight", "DataSync: the course payload was not stored")
    docsSetUp("DataSync: remove course \(id)") { done in
      client.pubnub.dataSync.removeEntity(id: id) { done($0) }
    }
  }

  // MARK: - Helpers

  private func preflightName() -> String {
    "docs-preflight-\(UUID().uuidString)"
  }

  /// Waits for `expectation`, and fails with the keyset feature named when it is not met in time.
  private func preflightWait(_ expectation: XCTestExpectation, feature: String, timeout: TimeInterval = 15) {
    guard XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed else {
      XCTFail("\(feature): \(expectation.expectationDescription) was not met within \(timeout)s")
      return
    }
  }
}

/// The entity payload the preflight writes: the fields the DataSync `course` sample reads.
private struct PreflightCourse: JSONCodable {
  let title: String
  let lessonCount: Int
  let isPublished: Bool
}

//
//  PresenceDocsSnippetTests.swift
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

/// Live tests for the presence samples of the docs.
///
/// Read samples print what the service returned, so each test first makes the state it reads (a subscriber, a group
/// membership or a presence state), then asserts what the sample printed and what the service holds.
/// A presence subscriber leaves, and the test waits until `hereNow` no longer lists it, before the cleanups run.
final class PresenceDocsSnippetTests: XCTestCase {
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

  func test_HereNow_SubscriberOnChannel_PrintsOccupancyAndOccupant() throws {
    // Arrange
    let client = try docsClient(.open, userId: "myUniqueUserId")
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["my_channel"])
    let capture = docsCaptureStdout()
    pubnub.subscribe(to: ["my_channel"], withPresence: true)
    wait(for: [connected], timeout: 15)
    _ = docsEventually(
      "HereNow: the subscriber is present on my_channel",
      read: { done in pubnub.hereNow(on: ["my_channel"]) { done($0) } },
      accept: { ($0["my_channel"]?.occupants ?? []).contains("myUniqueUserId") }
    )

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.here-now
    // Get presence information for a channel
    pubnub.hereNow(on: ["my_channel"]) { result in
      switch result {
      case let .success(presenceByChannel):
        print("Total channels: \(presenceByChannel.count)")
        print("Total occupancy across all channels: \(presenceByChannel.totalOccupancy)")

        if let myChannelPresence = presenceByChannel["my_channel"] {
          // Print the occupancy for the channel
          print("The occupancy for `my_channel` is \(myChannelPresence.occupancy)")
          // Iterating over each occupant in the channel and printing their UUID
          myChannelPresence.occupants.forEach { occupant in
            print("Occupant UUID: \(occupant)")
          }
        }
      case let .failure(error):
        print("Failed hereNow Response: \(error.localizedDescription)")
      }
    }
    // snippet.end
    docsWaitForPrint(containing: "Occupant UUID: myUniqueUserId", in: capture)
    let text = capture.stop()

    // Assert
    docsAssertRecorded("Presence", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The occupancy for `my_channel` is "),
      "here-now did not print the occupancy of my_channel. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("Occupant UUID: myUniqueUserId"),
      "here-now did not print the subscriber. Captured: \(DocsRedact.redact(text))"
    )
    leavePresence(pubnub, channel: "my_channel", userId: "myUniqueUserId")
  }

  func test_HereNowWithoutUUIDs_SubscriberOnChannel_PrintsOccupancyForMyChannel() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["my_channel"])
    let capture = docsCaptureStdout()
    pubnub.subscribe(to: ["my_channel"], withPresence: true)
    wait(for: [connected], timeout: 15)
    _ = docsEventually(
      "HereNow without UUIDs: the subscriber is present on my_channel",
      read: { done in pubnub.hereNow(on: ["my_channel"]) { done($0) } },
      accept: { ($0["my_channel"]?.occupancy ?? 0) > 0 }
    )

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.here-now-2
    // Get presence information for a channel without UUIDs
    pubnub.hereNow(
      on: ["my_channel"],
      includeUUIDs: false
    ) { result in
      switch result {
      case let .success(presenceByChannel):
        if let myChannelPresence = presenceByChannel["my_channel"] {
          print("The occupancy for `my_channel` is \(myChannelPresence.occupancy)")
        }
      case let .failure(error):
        print("Failed hereNow Response: \(error.localizedDescription)")
      }
    }
    // snippet.end
    docsWaitForPrint(containing: "The occupancy for `my_channel`", in: capture, timeout: 5)
    let text = capture.stop()

    // Assert
    docsAssertRecorded("Presence", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The occupancy for `my_channel` is "),
      "here-now-2 did not print the occupancy. Captured: \(DocsRedact.redact(text))"
    )
    leavePresence(pubnub, channel: "my_channel", userId: "docs-snippets-user")
  }

  func test_HereNowChannelGroups_GroupWithSubscriber_PrintsChannelsOfTheGroup() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsSetUp("Channel Groups: add my-channel to my-channel-group", retry: .nonIdempotent) { done in
      pubnub.add(channels: ["my-channel"], to: "my-channel-group") { done($0) }
    }
    docsCleanUpAfterTest("Channel Groups: remove channel group my-channel-group") { done in
      pubnub.remove(channelGroup: "my-channel-group") { done($0) }
    }
    let connected = docsExpectConnected(pubnub, channels: ["my-channel"])
    let capture = docsCaptureStdout()
    pubnub.subscribe(to: ["my-channel"], withPresence: true)
    wait(for: [connected], timeout: 15)
    _ = docsEventually(
      "HereNow channel groups: the subscriber is present on my-channel",
      read: { done in pubnub.hereNow(on: [], and: ["my-channel-group"]) { done($0) } },
      accept: { $0["my-channel"] != nil }
    )

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.here-now-channel-groups
    // Get presence information for a channel group
    pubnub.hereNow(
      on: [],
      and: ["my-channel-group"]
    ) { result in
      switch result {
      case let .success(presenceByChannel):
        print("The `Dictionary` of channels mapped to their respective `PubNubPresence`: \(presenceByChannel)")
      case let .failure(error):
        print("Failed hereNow Response: \(error.localizedDescription)")
      }
    }
    // snippet.end
    docsWaitForPrint(containing: "The `Dictionary` of channels mapped", in: capture)
    let text = capture.stop()

    // Assert
    docsAssertRecorded("Presence", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("[\"my-channel\":"),
      "here-now-channel-groups did not print my-channel of the group. Captured: \(DocsRedact.redact(text))"
    )
    leavePresence(pubnub, channel: "my-channel", userId: "docs-snippets-user")
  }

  func test_WhereNow_SubscriberOnChannel_PrintsChannelsOfTheUser() throws {
    // Arrange
    let client = try docsClient(.open, userId: "my-unique-uuid")
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["my-channel"])
    let capture = docsCaptureStdout()
    pubnub.subscribe(to: ["my-channel"], withPresence: true)
    wait(for: [connected], timeout: 15)
    _ = docsEventually(
      "WhereNow: the user is present on my-channel",
      read: { done in pubnub.whereNow(for: "my-unique-uuid") { done($0) } },
      accept: { ($0["my-unique-uuid"] ?? []).contains("my-channel") }
    )

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.where-now
    // Get the channels that a specific UUID is present on
    pubnub.whereNow(for: "my-unique-uuid") { result in
      switch result {
      case let .success(channelsByUUID):
        print("A `Dictionary` of UUIDs mapped to their respective `Array` of channels they have presence on \(channelsByUUID)")
        if let channels = channelsByUUID["my-unique-uuid"] {
          print("The list of channel identifiers for the UUID `my-unique-uuid`: \(channels)")
        }
      case let .failure(error):
        print("Failed WhereNow Response: \(error.localizedDescription)")
      }
    }
    // snippet.end
    docsWaitForPrint(containing: "The list of channel identifiers", in: capture)
    let text = capture.stop()

    // Assert
    docsAssertRecorded("Presence", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The list of channel identifiers for the UUID `my-unique-uuid`: [\"my-channel\"]"),
      "where-now did not print the channel of the user. Captured: \(DocsRedact.redact(text))"
    )
    leavePresence(pubnub, channel: "my-channel", userId: "my-unique-uuid")
  }

  func test_SetPresenceState_ChannelAndGroup_StoresStateForUser() throws {
    // Arrange
    let client = try docsClient(.open, userId: "myUniqueUserId")
    let pubnub = client.pubnub
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.set-presence-state
    // Set the presence state for a channel and channel group
    pubnub.setPresence(
      state: ["new": "state"],
      on: ["channelSwift"],
      and: ["demo"]
    ) { result in
      switch result {
      case let .success(presenceSet):
        print("The presence State set as a `JSONCodable`: \(presenceSet)")
      case let .failure(error):
        print("Failed Set State Response: \(error.localizedDescription)")
      }
    }
    // snippet.end
    docsWaitForPrint(containing: "The presence State set", in: capture)
    let text = capture.stop()

    // Assert
    docsAssertRecorded("Presence", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The presence State set as a `JSONCodable`"),
      "set-presence-state did not print the state it set. Captured: \(DocsRedact.redact(text))"
    )
    let stored = docsEventually(
      "Set presence state: channelSwift holds the state of myUniqueUserId",
      read: { done in pubnub.getPresenceState(for: "myUniqueUserId", on: ["channelSwift"], and: ["demo"]) { done($0) } },
      accept: { $0.stateByChannel["channelSwift"]?.codableValue.dictionaryOptional?["new"] as? String == "state" }
    )
    XCTAssertEqual(stored?.stateByChannel["channelSwift"]?.codableValue.dictionaryOptional?["new"] as? String, "state")
  }

  func test_GetPresenceState_StoredState_PrintsStateOfTheUser() throws {
    // Arrange
    let client = try docsClient(.open, userId: "myUniqueUserId")
    let pubnub = client.pubnub
    docsSetUp("Presence: set the state of myUniqueUserId on channelSwift", retry: .nonIdempotent) { done in
      pubnub.setPresence(state: ["new": "state"], on: ["channelSwift"], and: ["demo"]) { done($0) }
    }
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-presence-state
    // Get the presence state for a channel and channel group
    pubnub.getPresenceState(
      for: pubnub.configuration.uuid,
      on: ["channelSwift"],
      and: ["demo"]
    ) { result in
      switch result {
      case let .success(uuid, stateByChannel):
        print("The UUID `\(uuid)` has the following presence state \(stateByChannel)")
      case let .failure(error):
        print("Failed Get State Response: \(error.localizedDescription)")
      }
    }
    // snippet.end
    docsWaitForPrint(containing: "The UUID `myUniqueUserId` has the following presence state", in: capture)
    let text = capture.stop()

    // Assert
    docsAssertRecorded("Presence", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The UUID `myUniqueUserId` has the following presence state"),
      "get-presence-state did not print the state. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(text.contains("new"), "get-presence-state did not print the stored key. Captured: \(DocsRedact.redact(text))")
  }

  func test_GetPresenceStateDecode_StoredStringState_PrintsStringValue() throws {
    // Arrange
    let client = try docsClient(.open, userId: "myUniqueUserId")
    let pubnub = client.pubnub
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-presence-state-decode
    // Get the presence state for a channel and decode it into a Dictionary type
    pubnub.setPresence(
      state: ["new": "state"],
      on: ["channelSwift"]
    ) { result in
      switch result {
      case let .success(presenceSet):
        print("The String value for `New` is: \(presenceSet.codableValue[rawValue: "new"] as? String)")
      case let .failure(error):
        print("Failed Set State Response: \(error.localizedDescription)")
      }
    }
    // snippet.end
    docsWaitForPrint(containing: "The String value for `New` is", in: capture)
    let text = capture.stop()

    // Assert
    docsAssertRecorded("Presence", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The String value for `New` is: Optional(\"state\")"),
      "get-presence-state-decode did not print the decoded value. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_GetPresenceStateDecodeCustomType_StoredState_PrintsDecodedObject() throws {
    // Arrange
    let client = try docsClient(.open, userId: "myUniqueUserId")
    let pubnub = client.pubnub
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-presence-state-decode-2
    // Declares the type to decode the state value into
    struct MyPresenceState: JSONCodable {
      var new: String
    }

    // Set the presence state for a channel and decode it into a custom type
    pubnub.setPresence(
      state: ["new": "state"],
      on: ["channelSwift"]
    ) { result in
      switch result {
      case let .success(presenceSet):
        print("The Object representation is: \(try? presenceSet.codableValue.decode(MyPresenceState.self))")
      case let .failure(error):
        print("Failed Set State Response: \(error.localizedDescription)")
      }
    }
    // snippet.end
    docsWaitForPrint(containing: "The Object representation is", in: capture)
    let text = capture.stop()

    // Assert
    docsAssertRecorded("Presence", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("MyPresenceState(new: \"state\")"),
      "get-presence-state-decode-2 did not print the decoded object. Captured: \(DocsRedact.redact(text))"
    )
  }

  /// Ends the presence of `userId` on `channel` by unsubscribing, and waits until `hereNow` no longer lists it.
  private func leavePresence(_ pubnub: PubNub, channel: String, userId: String) {
    pubnub.unsubscribeAll()
    _ = docsEventually(
      "Presence: \(userId) leaves \(channel)",
      read: { done in pubnub.hereNow(on: [channel]) { done($0) } },
      accept: { !($0[channel]?.occupants.contains(userId) ?? false) }
    )
  }
}

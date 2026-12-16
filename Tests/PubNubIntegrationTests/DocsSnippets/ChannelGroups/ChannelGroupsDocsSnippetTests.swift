//
//  ChannelGroupsDocsSnippetTests.swift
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

/// Live tests for the channel group samples of the docs.
///
/// Each sample prints the result of its request. The test makes the state the sample reads, triggers the sample,
/// asserts what it printed, and reads the group back from the service. Every group a test touches is removed in a
/// cleanup registered before the test adds anything to it.
final class ChannelGroupsDocsSnippetTests: XCTestCase {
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

  func test_AddChannels_TwoChannels_AddsThemToGroup() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("Channel Groups: remove channel group SwiftGroup") { done in
      pubnub.remove(channelGroup: "SwiftGroup") { done($0) }
    }
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.add-channels
    // Add channels to a channel group
    pubnub.add(
      channels: ["channelSwift", "otherChannel"],
      to: "SwiftGroup"
    ) { result in
      switch result {
      case let .success(response):
        print("The channel-group `\(response.group)` had the following channels added: \(response.channels)")
      case let .failure(error):
        print("Failed Add Channels Response: \(error.localizedDescription)")
      }
    }
    // snippet.end
    docsWaitForPrint(containing: "had the following channels added", in: capture)
    let text = capture.stop()

    // Assert
    docsAssertRecorded("Channel Group", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The channel-group `SwiftGroup` had the following channels added:"),
      "add-channels did not print the group. Captured: \(DocsRedact.redact(text))"
    )
    let stored = docsEventually(
      "Add channels: SwiftGroup lists both channels",
      read: { done in pubnub.listChannels(for: "SwiftGroup") { done($0) } },
      accept: { $0.channels.contains("channelSwift") && $0.channels.contains("otherChannel") }
    )
    XCTAssertEqual(Set(stored?.channels ?? []), ["channelSwift", "otherChannel"])
  }

  func test_ListChannels_FamilyGroup_PrintsItsChannels() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("Channel Groups: remove channel group family") { done in
      pubnub.remove(channelGroup: "family") { done($0) }
    }
    docsSetUp("Channel Groups: add two channels to family", retry: .nonIdempotent) { done in
      pubnub.add(channels: ["channelSwift", "otherChannel"], to: "family") { done($0) }
    }
    _ = docsEventually(
      "List channels: family lists both channels",
      read: { done in pubnub.listChannels(for: "family") { done($0) } },
      accept: { $0.channels.count == 2 }
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.list-channels
    // List the channels in a channel group
    pubnub.listChannels(for: "family") { result in
      switch result {
      case let .success(response):
        print("The channel-group `\(response.group)` is made of the following channels: \(response.channels)")
      case let .failure(error):
        print("Failed Add Channels Response: \(error.localizedDescription)")
      }
    }
    // snippet.end
    docsWaitForPrint(containing: "is made of the following channels", in: capture)
    let text = capture.stop()

    // Assert
    docsAssertRecorded("Channel Group", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The channel-group `family` is made of the following channels:"),
      "list-channels did not print the group. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("channelSwift") && text.contains("otherChannel"),
      "list-channels did not print both channels. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_RemoveChannels_TwoChannels_RemovesThemFromGroup() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("Channel Groups: remove channel group SwiftGroup") { done in
      pubnub.remove(channelGroup: "SwiftGroup") { done($0) }
    }
    docsSetUp("Channel Groups: add two channels to SwiftGroup", retry: .nonIdempotent) { done in
      pubnub.add(channels: ["channelSwift", "otherChannel"], to: "SwiftGroup") { done($0) }
    }
    _ = docsEventually(
      "Remove channels: SwiftGroup lists both channels before the sample",
      read: { done in pubnub.listChannels(for: "SwiftGroup") { done($0) } },
      accept: { $0.channels.count == 2 }
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.remove-channels
    // Remove channels from a channel group
    pubnub.remove(
      channels: ["channelSwift", "otherChannel"],
      from: "SwiftGroup"
    ) { result in
      switch result {
      case let .success(response):
        print("The channel-group `\(response.group)` had the following channels removed: \(response.channels)")
      case let .failure(error):
        print("Failed Add Channels Response: \(error.localizedDescription)")
      }
    }
    // snippet.end
    docsWaitForPrint(containing: "had the following channels removed", in: capture)
    let text = capture.stop()

    // Assert
    docsAssertRecorded("Channel Group", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The channel-group `SwiftGroup` had the following channels removed:"),
      "remove-channels did not print the group. Captured: \(DocsRedact.redact(text))"
    )
    let stored = docsEventually(
      "Remove channels: SwiftGroup no longer lists the two channels",
      read: { done in pubnub.listChannels(for: "SwiftGroup") { done($0) } },
      accept: { !$0.channels.contains("channelSwift") && !$0.channels.contains("otherChannel") }
    )
    XCTAssertEqual(stored?.channels, [])
  }

  func test_ListChannelGroups_GroupExists_PrintsEmptyListAndGroupHoldsChannel() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("Channel Groups: remove channel group SwiftGroup") { done in
      pubnub.remove(channelGroup: "SwiftGroup") { done($0) }
    }
    docsSetUp("Channel Groups: add channelSwift to SwiftGroup", retry: .nonIdempotent) { done in
      pubnub.add(channels: ["channelSwift"], to: "SwiftGroup") { done($0) }
    }
    _ = docsEventually(
      "List channel groups: SwiftGroup lists channelSwift before the sample",
      read: { done in pubnub.listChannels(for: "SwiftGroup") { done($0) } },
      accept: { $0.channels == ["channelSwift"] }
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.list-channel-groups
    // List all channel groups
    pubnub.listChannelGroups { result in
      switch result {
      case let .success(channelGroups):
        print("List of all channel-groups: \(channelGroups)")
      case let .failure(error):
        print("Failed Channel Groups Response: \(error.localizedDescription)")
      }
    }
    // snippet.end
    docsWaitForPrint(containing: "List of all channel-groups:", in: capture)
    let text = capture.stop()

    // Assert
    docsAssertRecorded("Channel Group", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("List of all channel-groups: []"),
      "list-channel-groups did not print the observed empty list. Captured: \(DocsRedact.redact(text))"
    )
    let group = docsSettled(
      "List channel groups: SwiftGroup still holds channelSwift",
      read: { done in pubnub.listChannels(for: "SwiftGroup") { done($0) } },
      accept: { $0.channels == ["channelSwift"] }
    )
    XCTAssertEqual(group?.channels, ["channelSwift"])
  }

  func test_RemoveChannelGroup_GroupWithChannel_RemovesTheGroupChannels() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("Channel Groups: remove channel group SwiftGroup") { done in
      pubnub.remove(channelGroup: "SwiftGroup") { done($0) }
    }
    docsSetUp("Channel Groups: add channelSwift to SwiftGroup", retry: .nonIdempotent) { done in
      pubnub.add(channels: ["channelSwift"], to: "SwiftGroup") { done($0) }
    }
    _ = docsEventually(
      "Remove channel group: SwiftGroup lists channelSwift before the sample",
      read: { done in pubnub.listChannels(for: "SwiftGroup") { done($0) } },
      accept: { $0.channels == ["channelSwift"] }
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.remove-channel-group
    // Remove a channel group
    pubnub.remove(channelGroup: "SwiftGroup") { result in
      switch result {
      case let .success(channelGroup):
        print("The channel-group that was removed: \(channelGroup)")
      case let .failure(error):
        print("Failed Add Channels Response: \(error.localizedDescription)")
      }
    }
    // snippet.end
    docsWaitForPrint(containing: "The channel-group that was removed", in: capture)
    let text = capture.stop()

    // Assert
    docsAssertRecorded("Channel Group", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The channel-group that was removed: SwiftGroup"),
      "remove-channel-group did not print the group. Captured: \(DocsRedact.redact(text))"
    )
    let remaining = docsSettled(
      "Remove channel group: SwiftGroup lists no channels after the sample",
      read: { done in pubnub.listChannels(for: "SwiftGroup") { done($0) } },
      accept: { $0.channels.isEmpty }
    )
    XCTAssertEqual(remaining?.channels, [])
  }
}

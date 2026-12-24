//
//  MessagePersistenceDocsSnippetTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

// Sample text has long print lines that must stay byte-identical, so line_length is off for this file.
// swiftlint:disable line_length

import Foundation

// snippet.import
import PubNubSDK

// snippet.end
// lint: compile-only the sample's import, compiled with the test target

import XCTest

/// Live tests for the history samples of the docs.
///
/// A sample prints what it reads or deletes. Each test publishes or deletes through its own client, waits until the
/// service shows the state, then asserts what the sample printed and what the service holds.
final class MessagePersistenceDocsSnippetTests: XCTestCase {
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

  func test_FetchMessageHistory_StoredMessage_PrintsPayload() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("History: message history of my_channel") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }
    docsSetUp("History: publish to my_channel", retry: .nonIdempotent) { done in
      pubnub.publish(channel: "my_channel", message: "Hello history") { done($0) }
    }
    settledMessages(on: "my_channel", in: pubnub, "History: my_channel holds the message") { messages in
      messages.contains { $0.payload.codableValue.stringOptional == "Hello history" }
    }
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.fetch-message-history
    // Retrieve messages from a channel
    pubnub.fetchMessageHistory(for: ["my_channel"]) { result in
      switch result {
      case let .success(response):
        if let myChannelMessages = response.messagesByChannel["my_channel"] {
          // Iterating over each message in the channel and printing its payload
          myChannelMessages.forEach { historicalMessage in
            print("Message payload: \(historicalMessage.payload)")
          }
        }
        if let nextPage = response.next {
          print("The next page used for pagination: \(nextPage)")
        }
      case let .failure(error):
        print("Failed History Fetch Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "Message payload: ", in: capture)
    let text = capture.stop()

    docsAssertRecorded("History", in: client.recorder, since: recorderMark)
    XCTAssertTrue(text.contains("Hello history"), "History: the sample printed no stored payload. Captured: \(DocsRedact.redact(text))")
  }

  func test_FetchMessageHistoryEnd_NewerThanEnd_PrintsStoredPayload() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("History: message history of my_channel") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }
    docsSetUp("History: publish to my_channel", retry: .nonIdempotent) { done in
      pubnub.publish(channel: "my_channel", message: "Hello history") { done($0) }
    }
    settledMessages(on: "my_channel", in: pubnub, "History: my_channel holds the message") { messages in
      messages.contains { $0.payload.codableValue.stringOptional == "Hello history" }
    }
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.fetch-message-history-end
    // Retrieve messages that are newer or equal to a specific timetoken
    pubnub.fetchMessageHistory(
      for: ["my_channel"],
      page: PubNubBoundedPageBase(end: 13406746780720711)
    ) { result in
      switch result {
      case let .success(response):
        if let myChannelMessages = response.messagesByChannel["my_channel"] {
          // Iterating over each message in the channel and printing its payload
          myChannelMessages.forEach { historicalMessage in
            print("Message payload: \(historicalMessage.payload)")
          }
        }
        if let nextPage = response.next {
          print("The next page used for pagination: \(nextPage)")
        }
      case let .failure(error):
        print("Failed History Fetch Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "Message payload: ", in: capture)
    let text = capture.stop()

    docsAssertRecorded("History", in: client.recorder, since: recorderMark)
    XCTAssertTrue(text.contains("Hello history"), "History: the message newer than end was not printed. Captured: \(DocsRedact.redact(text))")
  }

  func test_FetchMessageHistoryStart_OlderThanStart_ExcludesNewerMessage() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("History: message history of my_channel") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }
    docsSetUp("History: publish to my_channel", retry: .nonIdempotent) { done in
      pubnub.publish(channel: "my_channel", message: "Hello history") { done($0) }
    }
    settledMessages(on: "my_channel", in: pubnub, "History: my_channel holds the message") { messages in
      messages.contains { $0.payload.codableValue.stringOptional == "Hello history" }
    }
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.fetch-message-history-start
    // Retrieve messages older than a specific timetoken (exclusive).
    // Exclusive means that the message associated with the `13406746780720711` timetoken will be excluded from the result.
    pubnub.fetchMessageHistory(
      for: ["my_channel"],
      page: PubNubBoundedPageBase(start: 13406746780720711)
    ) { result in
      switch result {
      case let .success(response):
        if let myChannelMessages = response.messagesByChannel["my_channel"] {
          // Iterating over each message in the channel and printing its payload
          myChannelMessages.forEach { historicalMessage in
            print("Message payload: \(historicalMessage.payload)")
          }
        }
        if let nextPage = response.next {
          print("The next page used for pagination: \(nextPage)")
        }
      case let .failure(error):
        print("Failed History Fetch Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("History", in: client.recorder, since: recorderMark)
    let text = capture.stop()

    XCTAssertFalse(text.contains("Message payload: "), "History: a message newer than start was returned. Captured: \(DocsRedact.redact(text))")
  }

  func test_FetchMessageHistoryLimit_ThreeChannels_PrintsChannelWithMessage() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("History: message history of channelSwift") { done in
      pubnub.deleteMessageHistory(from: "channelSwift") { done($0) }
    }
    docsSetUp("History: publish to channelSwift", retry: .nonIdempotent) { done in
      pubnub.publish(channel: "channelSwift", message: "Hello limit") { done($0) }
    }
    settledMessages(on: "channelSwift", in: pubnub, "History: channelSwift holds the message") { messages in
      messages.contains { $0.payload.codableValue.stringOptional == "Hello limit" }
    }
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.fetch-message-history-limit
    // Retrieve messages from multiple channels with a limit on the number of messages returned
    pubnub.fetchMessageHistory(
      for: ["channelSwift", "otherChannel", "myChannel"],
      page: PubNubBoundedPageBase(limit: 10)
    ) { result in
      switch result {
      case let .success(response):
        response.messagesByChannel.forEach { channel, messages in
          print("Channel `\(channel)` has the following messages: \(messages)")
        }
        if let nextPage = response.next {
          print("The next page used for pagination: \(nextPage)")
        }
      case let .failure(error):
        print("Failed History Fetch Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "Channel `channelSwift` has the following messages", in: capture)
    let text = capture.stop()

    docsAssertRecorded("History", in: client.recorder, since: recorderMark)
    XCTAssertTrue(text.contains("Hello limit"), "History: channelSwift printed no stored message. Captured: \(DocsRedact.redact(text))")
  }

  func test_FetchMessageHistoryIncludeMeta_StoredMessage_PrintsPayloadAndMetadata() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("History: message history of my_channel") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }
    docsSetUp("History: publish to my_channel", retry: .nonIdempotent) { done in
      pubnub.publish(channel: "my_channel", message: "Hello meta") { done($0) }
    }
    settledMessages(on: "my_channel", in: pubnub, "History: my_channel holds the message") { messages in
      messages.contains { $0.payload.codableValue.stringOptional == "Hello meta" }
    }
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.fetch-message-history-include-meta
    // Retrieve messages from a channel with metadata
    pubnub.fetchMessageHistory(
      for: ["my_channel"],
      includeMeta: true
    ) { result in
      switch result {
      case let .success(response):
        if let myChannelMessages = response.messagesByChannel["my_channel"] {
          // Iterating over each message in the channel to print its payload and metadata
          myChannelMessages.forEach { message in
            print("Message sent at \(message.published):")
            print("Payload: \(message.payload)")
            print("Metadata: \(String(describing: message.metadata))")
          }
        }
        if let nextPage = response.next {
          print("The next page used for pagination: \(nextPage)")
        }
      case let .failure(error):
        print("Failed History Fetch Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "Metadata: ", in: capture)
    let text = capture.stop()

    docsAssertRecorded("History", in: client.recorder, since: recorderMark)
    XCTAssertTrue(text.contains("Payload: Hello meta") || text.contains("Hello meta"), "History: the payload was not printed. Captured: \(DocsRedact.redact(text))")
  }

  func test_FetchMessageHistoryIncludeActions_ReactionOnMessage_PrintsAction() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("History: message history of my_channel") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }
    let published = try XCTUnwrap(docsSetUp("History: publish to my_channel", retry: .nonIdempotent) { done in
      pubnub.publish(channel: "my_channel", message: "Hello actions") { done($0) }
    })
    docsSetUp("History: add a reaction to the message", retry: .nonIdempotent) { done in
      pubnub.addMessageAction(
        channel: "my_channel", type: "reaction", value: "smiley_face", messageTimetoken: published
      ) { done($0) }
    }
    _ = docsSettled(
      "History: the message carries the reaction",
      read: { done in pubnub.fetchMessageHistory(for: ["my_channel"], includeActions: true) { done($0) } },
      accept: { history in
        (history.messagesByChannel["my_channel"] ?? []).contains { !$0.actions.isEmpty }
      }
    )

    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.fetch-message-history-include-actions
    // Retrieve messages from a channel with actions
    pubnub.fetchMessageHistory(
      for: ["my_channel"],
      includeActions: true
    ) { result in
      switch result {
      case let .success(response):
        if let myChannelMessages = response.messagesByChannel["my_channel"] {
          myChannelMessages.forEach { message in
            print("Message sent at \(message.published):")
            print("Actions: \(message.actions)")
          }
        }
        if let nextPage = response.next {
          print("The next page used for pagination: \(nextPage)")
        }
      case let .failure(error):
        print("Failed History Fetch Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "Actions: ", in: capture)
    let text = capture.stop()

    docsAssertRecorded("History", in: client.recorder, since: recorderMark)
    XCTAssertTrue(text.contains("smiley_face"), "History: the reaction was not printed. Captured: \(DocsRedact.redact(text))")
  }

  func test_DeleteMessageHistory_StoredMessage_RemovesHistory() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("History: message history of my_channel") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }
    docsSetUp("History: clear my_channel before the test") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }
    docsSetUp("History: publish to my_channel", retry: .nonIdempotent) { done in
      pubnub.publish(channel: "my_channel", message: "Hello history") { done($0) }
    }
    settledMessages(on: "my_channel", in: pubnub, "History: my_channel holds the message") { messages in
      messages.contains { $0.payload.codableValue.stringOptional == "Hello history" }
    }
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.delete-message-history
    // Delete all messages from a channel
    pubnub.deleteMessageHistory(
      from: "my_channel"
    ) { result in
      switch result {
      case .success:
        print("The message deletion was successful")
      case let .failure(error):
        print("Failed Message Deletion Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The message deletion was successful", in: capture)
    let text = capture.stop()

    docsAssertRecorded("History", in: client.recorder, since: recorderMark)
    XCTAssertTrue(text.contains("The message deletion was successful"), "History: no deletion confirmation. Captured: \(DocsRedact.redact(text))")
    let remaining = docsEventually(
      "History: my_channel is empty after the deletion",
      read: { done in pubnub.fetchMessageHistory(for: ["my_channel"]) { done($0) } },
      accept: { ($0.messagesByChannel["my_channel"] ?? []).isEmpty }
    )
    XCTAssertEqual((remaining?.messagesByChannel["my_channel"] ?? []).count, 0)
  }

  func test_DeleteMessageHistoryRange_MessageOutsideRange_KeepsMessage() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("History: message history of my_channel") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }
    docsSetUp("History: clear my_channel before the test") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }
    docsSetUp("History: publish to my_channel", retry: .nonIdempotent) { done in
      pubnub.publish(channel: "my_channel", message: "Hello history") { done($0) }
    }
    settledMessages(on: "my_channel", in: pubnub, "History: my_channel holds the message") { messages in
      messages.contains { $0.payload.codableValue.stringOptional == "Hello history" }
    }
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.delete-specific-message-from-history
    // Delete a specific message from a channel
    pubnub.deleteMessageHistory(
      from: "my_channel",
      start: 15526611838554309,
      end: 15526611838554310
    ) { result in
      switch result {
      case .success:
        print("The message deletion was successful")
      case let .failure(error):
        print("Failed Message Deletion Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The message deletion was successful", in: capture)
    let text = capture.stop()

    docsAssertRecorded("History", in: client.recorder, since: recorderMark)
    XCTAssertTrue(text.contains("The message deletion was successful"), "History: no deletion confirmation. Captured: \(DocsRedact.redact(text))")
    let kept = settledMessages(on: "my_channel", in: pubnub, "History: the message outside the range is kept") { messages in
      messages.count == 1 && messages.contains { $0.payload.codableValue.stringOptional == "Hello history" }
    }
    XCTAssertEqual(kept?.count, 1)
  }

  func test_MessageCounts_OneMessage_PrintsCount() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("History: message history of my_channel") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }
    docsSetUp("History: clear my_channel before the test") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }
    docsSetUp("History: publish to my_channel", retry: .nonIdempotent) { done in
      pubnub.publish(channel: "my_channel", message: "Hello count") { done($0) }
    }
    _ = docsSettled(
      "MessageCounts: my_channel counts one message",
      read: { done in pubnub.messageCounts(channels: ["my_channel"]) { done($0) } },
      accept: { $0["my_channel"] == 1 }
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.message-counts
    // Retrieve the message count for a channel
    pubnub.messageCounts(channels: ["my_channel"]) { result in
      switch result {
      case let .success(messageCountByChannel):
        if let myChannelCount = messageCountByChannel["my_channel"] {
          print("The current message count for `my_channel` is \(myChannelCount)")
        }
      case let .failure(error):
        print("Failed Message Count Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The current message count for `my_channel` is 1", in: capture)
    let text = capture.stop()

    docsAssertRecorded("History", in: client.recorder, since: recorderMark)
    XCTAssertTrue(text.contains("`my_channel` is 1"), "History: the count was not printed. Captured: \(DocsRedact.redact(text))")
  }

  func test_MessageCountsMultipleChannels_MixedCounts_PrintsEachCount() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    for channel in ["my_channel", "other_channel", "their_channel"] {
      docsCleanUpAfterTest("History: message history of \(channel)") { done in
        pubnub.deleteMessageHistory(from: channel) { done($0) }
      }
      docsSetUp("History: clear \(channel) before the test") { done in
        pubnub.deleteMessageHistory(from: channel) { done($0) }
      }
    }
    docsSetUp("History: publish to my_channel", retry: .nonIdempotent) { done in
      pubnub.publish(channel: "my_channel", message: "Hello count") { done($0) }
    }
    for index in 1...2 {
      docsSetUp("History: publish \(index) to other_channel", retry: .nonIdempotent) { done in
        pubnub.publish(channel: "other_channel", message: "Hello count \(index)") { done($0) }
      }
    }
    _ = docsSettled(
      "MessageCounts: the channels count 1, 2 and 0 messages",
      read: { done in pubnub.messageCounts(channels: ["my_channel", "other_channel", "their_channel"]) { done($0) } },
      accept: { $0["my_channel"] == 1 && $0["other_channel"] == 2 && $0["their_channel"] == 0 }
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.message-counts-multiple-channels
    // Retrieve the message count for multiple channels
    pubnub.messageCounts(
      channels: ["my_channel", "other_channel", "their_channel"],
      timetoken: 15526611838554310
    ) { result in
      switch result {
      case let .success(messageCountByChannel):
        messageCountByChannel.forEach { channel, messageCount in
          print("The current message count for `\(channel)` is \(messageCount)")
        }
      case let .failure(error):
        print("Failed Message Count Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint("the three counts", in: capture) { text in
      text.contains("`my_channel` is 1") && text.contains("`other_channel` is 2") && text.contains("`their_channel` is 0")
    }
    let text = capture.stop()

    docsAssertRecorded("History", in: client.recorder, since: recorderMark)
    XCTAssertTrue(text.contains("`my_channel` is 1"), "History: my_channel count not printed. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(text.contains("`other_channel` is 2"), "History: other_channel count not printed. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(text.contains("`their_channel` is 0"), "History: their_channel count not printed. Captured: \(DocsRedact.redact(text))")
  }

  func test_MessageCountsDifferentTimetokens_MixedCounts_PrintsEachCount() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    for channel in ["my_channel", "other_channel", "their_channel"] {
      docsCleanUpAfterTest("History: message history of \(channel)") { done in
        pubnub.deleteMessageHistory(from: channel) { done($0) }
      }
      docsSetUp("History: clear \(channel) before the test") { done in
        pubnub.deleteMessageHistory(from: channel) { done($0) }
      }
    }
    docsSetUp("History: publish to my_channel", retry: .nonIdempotent) { done in
      pubnub.publish(channel: "my_channel", message: "Hello count") { done($0) }
    }
    for index in 1...2 {
      docsSetUp("History: publish \(index) to other_channel", retry: .nonIdempotent) { done in
        pubnub.publish(channel: "other_channel", message: "Hello count \(index)") { done($0) }
      }
    }
    _ = docsSettled(
      "MessageCounts: the channels count 1, 2 and 0 messages",
      read: { done in
        pubnub.messageCounts(channels: ["my_channel": 15526611838554309, "other_channel": 15526611838554310, "their_channel": 1]) { done($0) }
      },
      accept: { $0["my_channel"] == 1 && $0["other_channel"] == 2 && $0["their_channel"] == 0 }
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.message-counts-multiple-channels-different-timetokens
    // Retrieve the message count for multiple channels with different timetokens
    pubnub.messageCounts(
      channels: [
        "my_channel": 15526611838554309,
        "other_channel": 15526611838554310,
        "their_channel": 1
      ]
    ) { result in
      switch result {
      case let .success(messageCountByChannel):
        messageCountByChannel.forEach { channel, messageCount in
          print("The current message count for `\(channel)` is \(messageCount)")
        }
      case let .failure(error):
        print("Failed Message Count Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint("the three counts", in: capture) { text in
      text.contains("`my_channel` is 1") && text.contains("`other_channel` is 2") && text.contains("`their_channel` is 0")
    }
    let text = capture.stop()

    docsAssertRecorded("History", in: client.recorder, since: recorderMark)
    XCTAssertTrue(text.contains("`my_channel` is 1"), "History: my_channel count not printed. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(text.contains("`other_channel` is 2"), "History: other_channel count not printed. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(text.contains("`their_channel` is 0"), "History: their_channel count not printed. Captured: \(DocsRedact.redact(text))")
  }

  /// Reads the message history of `channel` until `accept` holds for its messages, and returns them.
  @discardableResult
  private func settledMessages(
    on channel: String,
    in pubnub: PubNub,
    _ description: String,
    accept: @escaping ([PubNubMessage]) -> Bool
  ) -> [PubNubMessage]? {
    let history = docsSettled(
      description,
      read: { done in pubnub.fetchMessageHistory(for: [channel], includeCustomMessageType: true) { done($0) } },
      accept: { accept($0.messagesByChannel[channel] ?? []) }
    )
    return history?.messagesByChannel[channel]
  }
}

// swiftlint:enable line_length

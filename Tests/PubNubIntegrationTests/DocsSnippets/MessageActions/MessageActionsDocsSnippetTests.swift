//
//  MessageActionsDocsSnippetTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

// Sample text has long print lines that must stay byte-identical, so line_length is off for this file.
// swiftlint:disable line_length

// snippet.import
import PubNubSDK
import Foundation

// snippet.end
// lint: compile-only the sample's import, compiled with the test target

import XCTest

/// Live tests for the message action samples of the docs.
///
/// Each test adds or reads reactions on `my_channel` and asserts what the sample printed and what the service holds.
final class MessageActionsDocsSnippetTests: XCTestCase {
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

  func test_AddMessageAction_ReactionOnMessage_StoresReaction() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("MessageActions: message history of my_channel") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }
    var createdAction: PubNubMessageAction?
    docsCleanUpAfterTest("MessageActions: the reaction added to my_channel") { done in
      guard let action = createdAction else {
        done(.success(()))
        return
      }
      pubnub.removeMessageActions(
        channel: "my_channel", message: action.messageTimetoken, action: action.actionTimetoken
      ) { done($0.map { _ in () }) }
    }

    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.add-message-action
    // Add a message action to already existing message published at a specific timetoken
    pubnub.addMessageAction(
      channel: "my_channel",
      type: "reaction",
      value: "smiley_face",
      messageTimetoken: 15_610_547_826_969_050
    ) { result in
      switch result {
      case let .success(messageAction):
        print("Action type \(messageAction.actionType) added at \(messageAction.actionTimetoken) with value \(messageAction.actionValue)")
        print("`\(messageAction.publisher)` added action onto message \(messageAction.messageTimetoken) on `\(messageAction.channel)`")
      case let .failure(error):
        print("Error from failed response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "Action type reaction added", in: capture)
    let text = capture.stop()

    docsAssertRecorded("Message Actions", in: client.recorder, since: recorderMark)
    XCTAssertTrue(text.contains("smiley_face"), "MessageActions: the sample printed no reaction. Captured: \(DocsRedact.redact(text))")
    let stored = docsSettled(
      "MessageActions: my_channel holds the reaction",
      read: { done in pubnub.fetchMessageActions(channel: "my_channel") { done($0) } },
      accept: { response in
        response.actions.contains { $0.actionValue == "smiley_face" && $0.messageTimetoken == 15_610_547_826_969_050 }
      }
    )
    createdAction = stored?.actions.first { $0.actionValue == "smiley_face" }
    XCTAssertEqual(createdAction?.actionType, "reaction")
    XCTAssertEqual(createdAction?.messageTimetoken, 15_610_547_826_969_050)
  }

  func test_RemoveMessageAction_PublishedMessageReaction_RemovesAction() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("MessageActions: message history of my_channel") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }
    let capture = docsCaptureStdout()
    let requests = client.recorder.records(named: "Message Actions").count

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.remove-message-action
    // Publish a message, add an action to it, then remove that action
    pubnub.publish(channel: "my_channel", message: "Hello, PubNub!") { publishResult in
      switch publishResult {
      case let .success(messageTimetoken):
        pubnub.addMessageAction(
          channel: "my_channel",
          type: "reaction",
          value: "smiley_face",
          messageTimetoken: messageTimetoken
        ) { addResult in
          switch addResult {
          case let .success(messageAction):
            // Both timetokens come from the add response
            pubnub.removeMessageActions(
              channel: "my_channel",
              message: messageAction.messageTimetoken,
              action: messageAction.actionTimetoken
            ) { result in
              switch result {
              case let .success(response):
                print("Action \(response.action) was removed from message \(response.message) on \(response.channel)")
              case let .failure(error):
                print("Error from failed response: \(error.localizedDescription)")
              }
            }
          case let .failure(error):
            print("Error from failed response: \(error.localizedDescription)")
          }
        }
      case let .failure(error):
        print("Error from failed response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "was removed from message", in: capture)
    let text = capture.stop()

    // The sample adds one action and then removes it, so both requests must have succeeded
    docsAssertRecorded("Message Actions", in: client.recorder, since: recorderMark, count: 2)
    XCTAssertTrue(text.contains("was removed from message"), "MessageActions: the removal printed no confirmation. Captured: \(DocsRedact.redact(text))")
    let remaining = docsSettled(
      "MessageActions: my_channel holds no smiley_face reaction after the removal",
      read: { done in pubnub.fetchMessageActions(channel: "my_channel") { done($0) } },
      accept: { response in !response.actions.contains { $0.actionValue == "smiley_face" } }
    )
    XCTAssertNotNil(remaining)
  }

  func test_FetchMessageActions_ReactionOnMessage_PrintsActions() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("MessageActions: message history of my_channel") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }
    var createdAction: PubNubMessageAction?
    docsCleanUpAfterTest("MessageActions: the reaction added to my_channel") { done in
      guard let action = createdAction else {
        done(.success(()))
        return
      }
      pubnub.removeMessageActions(
        channel: "my_channel", message: action.messageTimetoken, action: action.actionTimetoken
      ) { done($0.map { _ in () }) }
    }
    let published = try XCTUnwrap(docsSetUp("MessageActions: publish to my_channel", retry: .nonIdempotent) { done in
      pubnub.publish(channel: "my_channel", message: "Hello actions") { done($0) }
    })
    let added = try XCTUnwrap(docsSetUp("MessageActions: add a reaction to the message", retry: .nonIdempotent) { done in
      pubnub.addMessageAction(channel: "my_channel", type: "reaction", value: "smiley_face", messageTimetoken: published) { done($0) }
    })
    createdAction = added
    let listed = docsSettled(
      "MessageActions: my_channel lists the reaction",
      read: { done in pubnub.fetchMessageActions(channel: "my_channel") { done($0) } },
      accept: { response in response.actions.contains { $0.actionTimetoken == added.actionTimetoken } }
    )
    XCTAssertNotNil(listed)

    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.fetch-message-actions
    // Fetch all message actions for a channel
    pubnub.fetchMessageActions(channel: "my_channel") { result in
      switch result {
      case let .success(response):
        print("The actions for the channel \(response.actions)")
        print("The next page used for pagination: \(String(describing: response.next))")
      case let .failure(error):
        print("Error from failed response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The actions for the channel", in: capture)
    let text = capture.stop()

    docsAssertRecorded("Message Actions", in: client.recorder, since: recorderMark)
    XCTAssertTrue(text.contains("smiley_face"), "MessageActions: the reaction was not printed. Captured: \(DocsRedact.redact(text))")
  }
}

// swiftlint:enable line_length

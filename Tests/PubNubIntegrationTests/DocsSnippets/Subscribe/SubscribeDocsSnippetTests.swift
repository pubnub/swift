//
//  SubscribeDocsSnippetTests.swift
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

/// Live tests for the subscribe samples of the docs, except the Data Sync ones.
///
/// A subscription sample only sets up a subscription or a listener and prints what it receives. Each test triggers the
/// event from outside the markers, captures what the sample prints, and asserts it. Subscription state is read from the
/// client the test built, through `subscribedChannels` and `subscribedChannelGroups`.
final class SubscribeDocsSnippetTests: XCTestCase {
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

  func test_BasicUsage_ChannelSubscription_SubscribesToChannel() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["channel"])

    // Act
    // snippet.basic-usage
    // Create a subscription for a Pub/Sub channel
    let subscription = pubnub.channel("channel").subscription(options: ReceivePresenceEvents())
    // Triggers the subscription
    subscription.subscribe()
    // snippet.end

    // Assert
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(Set(pubnub.subscribedChannels), ["channel", "channel-pnpres"])
  }

  func test_SubscriptionSetAddRemove_SetSubscribe_SubscribesToRemainingTargets() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["weather-updates"], groups: ["news-feed"])

    // Act
    // snippet.subscription-set-add-remove
    // Create a reference to a Pub/Sub channel
    let weatherChannel = pubnub.channel("weather-updates")
    // Create a reference to a Pub/Sub channel group
    let newsGroup = pubnub.channelGroup("news-feed")

    // Create a SubscriptionSet object from the values above
    let subscriptionSet = pubnub.subscription(targets: [weatherChannel, newsGroup])

    // Create a subscription for another Pub/Sub channel to demonstrate
    // adding and removing to/from a SubscriptionSet
    let sportsSubscription = pubnub.channel("sports-scores").subscription()

    // An example of how to add/remove a `sportsSubscription` to/from a SubscriptionSet
    subscriptionSet.add(subscription: sportsSubscription)
    subscriptionSet.remove(subscription: sportsSubscription)

    // Triggers `.subscribe()` on the SubscriptionSet, initiating subscriptions to everything it contains
    subscriptionSet.subscribe()
    // snippet.end

    // Assert
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(pubnub.subscribedChannels, ["weather-updates"])
    XCTAssertEqual(pubnub.subscribedChannelGroups, ["news-feed"])
  }

  func test_Clone_SubscriptionAndSetClones_SubscribeToSameTargets() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["channel", "channelName"], groups: ["channelGroup"])

    // Act
    // snippet.clone
    // Create a subscription set containing a Pub/Sub channel and channel group
    let subscriptionSet = pubnub.subscription(
      targets: [pubnub.channel("channel"), pubnub.channelGroup("channelGroup")],
      options: ReceivePresenceEvents()
    )
    // Create a subscription for a Pub/Sub channel
    let subscription = pubnub
      .channel("channelName")
      .subscription()

    let clonedSubscriptionSet = subscriptionSet.clone()
    let clonedSubscription = subscription.clone()
    // snippet.end
    clonedSubscriptionSet.subscribe()
    clonedSubscription.subscribe()

    // Assert
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(Set(pubnub.subscribedChannels), ["channel", "channel-pnpres", "channelName"])
    XCTAssertEqual(Set(pubnub.subscribedChannelGroups), ["channelGroup", "channelGroup-pnpres"])
  }

  func test_Unsubscribe_SubscriptionAndSet_LeavesNothingSubscribed() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let subscriptionSet = pubnub.subscription(
      targets: [pubnub.channel("channel"), pubnub.channelGroup("channelGroup")],
      options: ReceivePresenceEvents()
    )
    let subscription = pubnub
      .channel("channelName")
      .subscription()
    let connected = docsExpectConnected(pubnub, channels: ["channel", "channelName"], groups: ["channelGroup"])
    subscription.subscribe()
    subscriptionSet.subscribe()
    wait(for: [connected], timeout: 15)

    // Act
    // snippet.unsubscribe
    subscription.unsubscribe()
    subscriptionSet.unsubscribe()
    // snippet.end

    // Assert
    let remaining = docsEventually(
      "Unsubscribe: no channel or channel group stays subscribed",
      read: { done in done(.success(pubnub.subscribedChannels + pubnub.subscribedChannelGroups)) },
      accept: { $0.isEmpty }
    )
    XCTAssertEqual(remaining, [])
  }

  func test_Subscription_ChannelNameSubscription_SubscribesToChannelName() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let connected = docsExpectConnected(pubnub, channels: ["channelName"])

    // Act
    // snippet.subscription
    // Create a subscription for a Pub/Sub channel
    let subscription = pubnub
      .channel("channelName")
      .subscription()

    // snippet.end
    subscription.subscribe()

    // Assert
    wait(for: [connected], timeout: 15)
    XCTAssertEqual(pubnub.subscribedChannels, ["channelName"])
  }

  func test_OnMessage_PersonPayload_PrintsDecodedPerson() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let subscription = pubnub.channel("channelName").subscription()
    let connected = docsExpectConnected(pubnub, channels: ["channelName"])
    let capture = docsCaptureStdout()

    // Act
    // snippet.on-message
    // Defines a custom type that can be used to decode the message payload
    struct Person: JSONCodable {
      var lastName: String
      var firstName: String
      var age: Int
    }

    // Add a listener for Message events
    subscription.onMessage = { message in
      // Example showing how to decode the message payload as the custom Person type defined above
      if let person = try? message.payload.decode(Person.self) {
        print("Person object decoded successfully")
        print("Person details: \(person.lastName), \(person.firstName), \(person.age)")
      }
      // Example showing how to decode the message payload as a raw [String: Any] dictionary
      else if let dictionary = message.payload.codableValue.dictionaryOptional {
        print("Dictionary decoded successfully: \(dictionary)")
      }
      // Example showing how to decode the message payload as a raw [Any] array
      else if let array = message.payload.codableValue.arrayOptional {
        print("Array decoded successfully: \(array)")
      }
      // Example showing how to decode the message payload as a String scalar value.
      // If you need other scalar types, you can use the properties listed below:
      //
      // - .intOptional - to decode payload as an Int value
      // - .boolOptional - to decode payload as a Bool value
      // - .doubleOptional - to decode payload as a Double value
      else if let scalarValue = message.payload.codableValue.stringOptional {
        print("Scalar value: \(scalarValue)")
      }
      // Fallback when the message payload cannot be decoded
      else {
        print("Failed to decode the message payload")
      }
    }
    // snippet.end
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    let person = Person(lastName: "Doe", firstName: "Jane", age: 30)
    docsSetUp("Subscribe: publish a Person to channelName", retry: .nonIdempotent) { done in
      pubnub.publish(channel: "channelName", message: person) { done($0) }
    }
    docsWaitForPrint(containing: "Person details: Doe, Jane, 30", in: capture)
    let text = capture.stop()

    // Assert
    XCTAssertTrue(
      text.contains("Person object decoded successfully"),
      "on-message did not decode the Person. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("Person details: Doe, Jane, 30"),
      "on-message did not print the Person details. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_OnPresence_SecondClientJoins_PrintsOccupantsJoined() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let subscription = pubnub.channel("channelName").subscription(options: ReceivePresenceEvents())
    let connected = docsExpectConnected(pubnub, channels: ["channelName"])
    let second = try docsClient(.open, userId: "docs-snippets-second")
    let secondSubscription = second.pubnub.channel("channelName").subscription(options: ReceivePresenceEvents())
    let secondConnected = docsExpectConnected(second.pubnub, channels: ["channelName"])
    let capture = docsCaptureStdout()

    // Act
    // snippet.on-presence
    // Add a listener to receive Presence events (requires a subscription with presence)
    subscription.onPresence = { presenceChange in
      for action in presenceChange.actions {
        switch action {
        case let .join(uuids):
          print("Occupants joined at \(presenceChange.timetoken): \(uuids)")
        case let .leave(uuids):
          print("Occupants left at \(presenceChange.timetoken): \(uuids)")
        case let .timeout(uuids):
          print("Occupants timed-out at \(presenceChange.timetoken): \(uuids)")
        case let .stateChange(uuid, state):
          print("\(uuid) changed state to \(state) at \(presenceChange.timetoken)")
        }
      }
    }
    // snippet.end
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    secondSubscription.subscribe()
    wait(for: [secondConnected], timeout: 15)
    docsWaitForPrint("on-presence: a join line names the second client", in: capture) { text in
      text.contains("Occupants joined at") && text.contains("docs-snippets-second")
    }
    let text = capture.stop()

    // Assert
    XCTAssertTrue(text.contains("Occupants joined at"), "on-presence did not print a join. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(
      text.contains("docs-snippets-second"),
      "on-presence did not print the second client's join. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_OnPresenceEventAction_SecondClientJoins_PrintsSingleJoin() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let subscription = pubnub.channel("channelName").subscription(options: ReceivePresenceEvents())
    let connected = docsExpectConnected(pubnub, channels: ["channelName"])
    // A user id no other test uses, so it can't still be present from an earlier test
    let secondUserId = "docs-snippets-event-action"
    let second = try docsClient(.open, userId: secondUserId)
    let secondSubscription = second.pubnub.channel("channelName").subscription(options: ReceivePresenceEvents())
    let secondConnected = docsExpectConnected(second.pubnub, channels: ["channelName"])
    let capture = docsCaptureStdout()

    // Act
    // snippet.on-presence-event-action
    // Tell an interval summary apart from a single join, leave, timeout, or state change
    subscription.onPresence = { presenceChange in
      if presenceChange.eventAction == .interval {
        if presenceChange.refreshHereNow {
          print("Too many changes to list at \(presenceChange.timetoken): call hereNow for the occupants")
        } else {
          print("Changes since the previous interval at \(presenceChange.timetoken): \(presenceChange.actions)")
        }
      } else {
        let event = presenceChange.eventAction?.rawValue ?? "change"
        print("Single \(event) at \(presenceChange.timetoken): \(presenceChange.actions)")
      }
    }
    // snippet.end
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    secondSubscription.subscribe()
    wait(for: [secondConnected], timeout: 15)
    docsWaitForPrint("on-presence-event-action: a single join names the second client", in: capture) { text in
      text.components(separatedBy: "\n").contains { $0.hasPrefix("Single join at") && $0.contains(secondUserId) }
    }
    let text = capture.stop()

    // Assert
    let secondJoin = text.components(separatedBy: "\n").filter { $0.contains(secondUserId) }
    XCTAssertTrue(
      secondJoin.contains { $0.hasPrefix("Single join at") },
      "on-presence-event-action did not report the second client's join as a single join. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertFalse(
      secondJoin.contains { $0.hasPrefix("Changes since the previous interval") },
      "on-presence-event-action reported the second client's join as an interval. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_OnMessageAction_AddedAction_PrintsAddedMessageAction() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let subscription = pubnub.channel("channelName").subscription()
    let connected = docsExpectConnected(pubnub, channels: ["channelName"])
    let capture = docsCaptureStdout()
    var addedAction: PubNubMessageAction?
    docsCleanUpAfterTest("Message Actions: remove the reaction on channelName") { done in
      guard let action = addedAction else {
        done(.success(()))
        return
      }
      pubnub.removeMessageActions(
        channel: "channelName",
        message: action.messageTimetoken,
        action: action.actionTimetoken
      ) { done($0.map { _ in () }) }
    }

    // Act
    // snippet.on-message-action
    // Add a listener to receive Message Action events
    subscription.onMessageAction = { messageActionEvent in
      switch messageActionEvent {
      case let .added(messageAction):
        print("Message action added in \(messageAction.channel) channel at message timetoken \(messageAction.messageTimetoken)")
      case let .removed(messageAction):
        print("A message reaction with the timetoken of \(messageAction.actionTimetoken) has been removed")
      }
    }
    // snippet.end
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    let messageTimetoken = try XCTUnwrap(docsSetUp(
      "Message Actions: publish a message to channelName",
      retry: .nonIdempotent
    ) { done in
      pubnub.publish(channel: "channelName", message: "docs-snippets-action") { done($0) }
    })
    addedAction = try XCTUnwrap(docsSetUp("Message Actions: add a reaction to the message", retry: .nonIdempotent) { done in
      pubnub.addMessageAction(
        channel: "channelName",
        type: "reaction",
        value: "smiley",
        messageTimetoken: messageTimetoken
      ) { done($0) }
    })
    docsWaitForPrint(containing: "Message action added in channelName channel", in: capture)
    let text = capture.stop()

    // Assert
    XCTAssertTrue(
      text.contains("Message action added in channelName channel at message timetoken \(messageTimetoken)"),
      "on-message-action did not print the added action. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_OnAppContext_ChannelMetadataSet_PrintsChangesDetected() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let subscription = pubnub.channel("channelName").subscription()
    let connected = docsExpectConnected(pubnub, channels: ["channelName"])
    let capture = docsCaptureStdout()
    docsCleanUpAfterTest("App Context: remove channel metadata channelName") { done in
      pubnub.removeChannelMetadata("channelName") { done($0) }
    }

    // Act
    // snippet.on-app-context
    // Add a listener to receive App Context user, channel, and membership metadata events
    subscription.onAppContext = { appContextEvent in
      switch appContextEvent {
      case let .userMetadataSet(changeset):
        print("User metadata changes detected for \(changeset.metadataId) at \(changeset.updated).")
        print("All changes made to the object: \(changeset.changes)")
        print("To apply these changes, fetch the relevant object and call `changeset.apply(to: otherUserMetadata)`.")
      case let .userMetadataRemoved(metadataId):
        print("Metadata for User \(metadataId) removed")
      case let .channelMetadataSet(changeset):
        print("Channel metadata changes detected for \(changeset.metadataId) at \(changeset.updated).")
        print("All changes made to the object: \(changeset.changes)")
        print("To apply these changes, fetch the relevant object and call `changeset.apply(to: otherChannelMetadata)`.")
      case let .channelMetadataRemoved(metadataId: metadataId):
        print("Metadata for channel \(metadataId) removed")
      case let .membershipMetadataSet(membership):
        print("Membership set between \(membership.userMetadataId) and \(membership.channelMetadataId)")
      case let .membershipMetadataRemoved(membership):
        print("Membership removed between \(membership.userMetadataId) and \(membership.channelMetadataId)")
      }
    }
    // snippet.end
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    docsSetUp("App Context: set channel metadata channelName", retry: .create(recover: { done in
      pubnub.fetchChannelMetadata("channelName") { done($0) }
    })) { done in
      pubnub.setChannelMetadata(PubNubChannelMetadataBase(metadataId: "channelName", name: "Docs channel")) { done($0) }
    }
    docsWaitForPrint(containing: "Channel metadata changes detected for channelName", in: capture)
    let text = capture.stop()

    // Assert
    XCTAssertTrue(
      text.contains("Channel metadata changes detected for channelName"),
      "on-app-context did not print the channel metadata change. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_OnFileEvent_UploadedFile_PrintsUploadedFile() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let subscription = pubnub.channel("channelName").subscription()
    let connected = docsExpectConnected(pubnub, channels: ["channelName"])
    let capture = docsCaptureStdout()
    var uploadedFile: PubNubFile?
    docsCleanUpAfterTest("Files: remove the file uploaded to channelName") { done in
      guard let file = uploadedFile else {
        done(.success(()))
        return
      }
      pubnub.remove(fileId: file.fileId, filename: file.filename, channel: "channelName") { done($0.map { _ in () }) }
    }

    // Act
    // snippet.on-file-event
    // Add a listener to receive File events
    subscription.onFileEvent = { fileEvent in
      if case let .uploaded(fileInfo) = fileEvent {
        print("File uploaded: \(fileInfo)")
      }
    }
    // snippet.end
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    let upload = try XCTUnwrap(docsSetUp("Files: send a text file to channelName", retry: .nonIdempotent) { done in
      pubnub.send(
        .data(Data("docs-snippets".utf8), contentType: "text/plain"),
        channel: "channelName",
        remoteFilename: "docs-snippets.txt"
      ) { done($0) }
    })
    uploadedFile = upload.file
    docsWaitForPrint(containing: "File uploaded:", in: capture)
    let text = capture.stop()

    // Assert
    XCTAssertTrue(text.contains("File uploaded:"), "on-file-event did not print the upload. Captured: \(DocsRedact.redact(text))")
  }

  func test_OnEvents_PublishedMessage_PrintsReceivedEvents() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let subscription = pubnub.channel("channelName").subscription()
    let connected = docsExpectConnected(pubnub, channels: ["channelName"])
    let capture = docsCaptureStdout()

    // Act
    // snippet.on-events
    // Add a batched subscription event that possibly contains multiple events
    subscription.onEvents = { events in
      print("Received events: \(events)")
    }
    // snippet.end
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    docsSetUp("Subscribe: publish to channelName", retry: .nonIdempotent) { done in
      pubnub.publish(channel: "channelName", message: "docs-snippets-events") { done($0) }
    }
    docsWaitForPrint(containing: "Received events:", in: capture)
    let text = capture.stop()

    // Assert
    XCTAssertTrue(text.contains("Received events:"), "on-events did not print a batch. Captured: \(DocsRedact.redact(text))")
  }

  func test_OnEvent_PublishedMessage_PrintsMessageReceivedWithPublisher() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let subscription = pubnub.channel("channelName").subscription()
    let connected = docsExpectConnected(pubnub, channels: ["channelName"])
    let capture = docsCaptureStdout()

    // Act
    // snippet.on-event
    // Add a listener to capture single event
    subscription.onEvent = { event in
      switch event {
      case let .messageReceived(message):
        print("Message Received: \(message) Publisher: \(message.publisher ?? "defaultUUID")")
      case let .signalReceived(signal):
        print("Signal Received: \(signal)")
      case let .presenceChanged(presence):
        print("Presence event: \(presence)")
      case let .appContextChanged(appContextEvent):
        print("App Context metadata change event: \(appContextEvent)")
      case let .messageActionChanged(messageActionEvent):
        print("Message Reaction event: \(messageActionEvent)")
      case let .fileChanged(fileEvent):
        print("File event: \(fileEvent)")
      case let .dataSyncChanged(dataSyncEvent):
        print("Data Sync event: \(dataSyncEvent)")
      @unknown default:
        break
      }
    }
    // snippet.end
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    docsSetUp("Subscribe: publish to channelName", retry: .nonIdempotent) { done in
      pubnub.publish(channel: "channelName", message: "docs-snippets-event") { done($0) }
    }
    docsWaitForPrint(containing: "Message Received:", in: capture)
    let text = capture.stop()

    // Assert
    XCTAssertTrue(text.contains("Message Received:"), "on-event did not print the message. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(
      text.contains("Publisher: docs-snippets-user"),
      "on-event did not print the publisher of the message. Captured: \(DocsRedact.redact(text))"
    )
  }
}

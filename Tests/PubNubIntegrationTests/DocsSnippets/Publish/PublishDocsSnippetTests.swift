//
//  PublishDocsSnippetTests.swift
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

/// Live tests for the publish samples of the docs.
///
/// A sample only prints its result. Each test asserts the request the sample made, recorded by the client the test
/// hands it, and reads the stored message back through message history on the open keyset.
final class PublishDocsSnippetTests: XCTestCase {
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

  func test_Publish_TextMessage_StoresTextWithCustomMessageType() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("Publish: message history of my-channel") { done in
      pubnub.deleteMessageHistory(from: "my-channel") { done($0) }
    }

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.publish
    // Publish a message to a channel
    pubnub.publish(
      channel: "my-channel",
      message: "Hello from PubNub Swift SDK",
      customMessageType: "text-message"
    ) { result in
      switch result {
      case let .success(timetoken):
        print("Message Successfully Published at: \(timetoken)")
      case let .failure(error):
        print("Failed Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Publish", in: client.recorder, since: recorderMark)
    let stored = storedMessages(on: "my-channel", in: pubnub, "Publish: my-channel holds the text message") { messages in
      messages.contains { $0.payload.codableValue.stringOptional == "Hello from PubNub Swift SDK" }
    }
    let message = stored?.first { $0.payload.codableValue.stringOptional == "Hello from PubNub Swift SDK" }
    XCTAssertEqual(message?.customMessageType, "text-message")
  }

  func test_PublishDictionary_DictionaryPayload_StoresGreetingAndLocation() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("Publish: message history of my_channel") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.publish-dictionary
    /// Publish payload JSON equivalent to:
    ///
    /// ```
    /// {
    ///   "greeting": "hello",
    ///   "location": "right here"
    ///  }
    /// ```
    pubnub.publish(
      channel: "my_channel",
      message: ["greeting": "hello", "location": "right here"]
    ) { result in
      switch result {
      case let .success(timetoken):
        print("Message Successfully Published at: \(timetoken)")
      case let .failure(error):
        print("Failed Publish Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Publish", in: client.recorder, since: recorderMark)
    let stored = storedMessages(on: "my_channel", in: pubnub, "Publish: my_channel holds the dictionary payload") { messages in
      messages.contains { ($0.payload.codableValue.dictionaryOptional?["greeting"] as? String) == "hello" }
    }
    let message = stored?.first { ($0.payload.codableValue.dictionaryOptional?["greeting"] as? String) == "hello" }
    let dictionary = message?.payload.codableValue.dictionaryOptional
    XCTAssertEqual(dictionary?["greeting"] as? String, "hello")
    XCTAssertEqual(dictionary?["location"] as? String, "right here")
  }

  func test_PublishCustomType_CustomTypeMessage_StoresDecodablePayload() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("Publish: message history of my_channel") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }

    // Act
    // snippet.custom-type-message
    /// Ensure that your custom type implements `JSONCodable`
    struct Message: JSONCodable {
      var greeting: String
      var location: String
    }

    // snippet.end
    let recorderMark = client.recorder.mark()
    // snippet.publish-custom-type
    /// Publish payload JSON equivalent to:
    ///
    /// ```
    /// {
    ///   "greeting": "hello",
    ///   "location": "right here"
    ///  }
    /// ```
    pubnub.publish(
      channel: "my_channel",
      message: Message(greeting: "hello", location: "right here")
    ) { result in
      switch result {
      case let .success(timetoken):
        print("Message Successfully Published at: \(timetoken)")
      case let .failure(error):
        print("Failed Publish Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Publish", in: client.recorder, since: recorderMark)
    let stored = storedMessages(on: "my_channel", in: pubnub, "Publish: my_channel holds the custom type payload") { messages in
      messages.contains { (try? $0.payload.decode(Message.self))?.greeting == "hello" }
    }
    let message = stored?.first { (try? $0.payload.decode(Message.self))?.greeting == "hello" }
    let payload = try XCTUnwrap(message?.payload)
    let decoded = try payload.decode(Message.self)
    XCTAssertEqual(decoded.greeting, "hello")
    XCTAssertEqual(decoded.location, "right here")
  }

  func test_CustomTypeLocationAndCustomTypeCustomMessage_PublishMixed_StoresNestedLocation() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("Publish: message history of my_channel") { done in
      pubnub.deleteMessageHistory(from: "my_channel") { done($0) }
    }

    // Act
    // snippet.custom-type-location
    /// Ensure that your custom type implements `JSONCodable`
    struct Location: JSONCodable {
      var lat: Double
      var long: Double
    }

    // snippet.end
    // snippet.custom-type-custom-message
    /// Ensure that your custom type implements `JSONCodable`
    struct CustomMessage: JSONCodable {
      var greeting: String
      var location: Location
    }

    // snippet.end
    let recorderMark = client.recorder.mark()
    // snippet.publish-mixed
    /// Publish payload JSON equivalent to:
    ///
    /// ```
    /// {
    ///   "greeting": "hello",
    ///   "location": {
    ///     "lat": 37.782486,
    ///     "long": -122.395344
    ///   }
    /// }
    /// ```
    pubnub.publish(
      channel: "my_channel",
      message: CustomMessage(greeting: "hello", location: Location(lat: 37.782486, long: -122.395344))
    ) { result in
      switch result {
      case let .success(timetoken):
        print("Message Successfully Published at: \(timetoken)")
      case let .failure(error):
        print("Failed Publish Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Publish", in: client.recorder, since: recorderMark)
    let stored = storedMessages(on: "my_channel", in: pubnub, "Publish: my_channel holds the nested payload") { messages in
      messages.contains { (try? $0.payload.decode(CustomMessage.self))?.greeting == "hello" }
    }
    let message = stored?.first { (try? $0.payload.decode(CustomMessage.self))?.greeting == "hello" }
    let payload = try XCTUnwrap(message?.payload)
    let decoded = try payload.decode(CustomMessage.self)
    XCTAssertEqual(decoded.greeting, "hello")
    XCTAssertEqual(decoded.location.lat, 37.782486)
    XCTAssertEqual(decoded.location.long, -122.395344)
  }

  func test_PublishApnsMessage_PushPayloads_StoresAllThreeKeys() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("Publish: message history of my-channel") { done in
      pubnub.deleteMessageHistory(from: "my-channel") { done($0) }
    }

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.publish-apns-message
    // Publish a message to a channel with APNS and FCM payloads
    let pushMessage = PubNubPushMessage(
      apns: PubNubAPNSPayload(
        aps: APSPayload(alert: .object(.init(title: "Apple Message")), badge: 1, sound: .string("default")),
        pubnub: [.init(
          targets: [.init(topic: "com.pubnub.swift", environment: .production)],
          collapseID: "SwiftSDK",
          pushType: .alert
        )],
        payload: "Push Message from PubNub Swift SDK"
      ),
      fcm: PubNubFCMPayload(
        payload: "Push Message from PubNub Swift SDK",
        target: .topic("com.pubnub.swift"),
        notification: FCMNotificationPayload(title: "Android Message"),
        android: FCMAndroidPayload(collapseKey: "SwiftSDK", notification: FCMAndroidNotification(sound: "default"))
      ),
      additional: "Push Message from PubNub Swift SDK"
    )

    pubnub.publish(
      channel: "my-channel",
      message: pushMessage
    ) { result in
      switch result {
      case let .success(timetoken):
        print("Message Successfully Published at: \(timetoken)")
      case let .failure(error):
        print("Failed Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Publish", in: client.recorder, since: recorderMark)
    let stored = storedMessages(on: "my-channel", in: pubnub, "Publish: my-channel holds the push message") { messages in
      messages.contains { $0.payload.codableValue.dictionaryOptional?["pn_apns"] != nil }
    }
    let message = stored?.first { $0.payload.codableValue.dictionaryOptional?["pn_apns"] != nil }
    let dictionary = message?.payload.codableValue.dictionaryOptional
    XCTAssertNotNil(dictionary?["pn_apns"])
    XCTAssertNotNil(dictionary?["pn_fcm"])
    XCTAssertEqual(dictionary?["data"] as? String, "Push Message from PubNub Swift SDK")
  }

  func test_Fire_TextMessage_ReturnsTimetokenToTheSample() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.fire
    // Publish a message to PubNub Functions Event Handlers
    pubnub.fire(
      channel: "my-channel",
      message: "Hello from PubNub Swift SDK"
    ) { result in
      switch result {
      case let .success(timetoken):
        print("Message Successfully Published at: \(timetoken)")
      case let .failure(error):
        print("Failed Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    docsWaitForPrint(containing: "Message Successfully Published at: ", in: capture)
    let text = capture.stop()

    // Assert
    docsAssertRecorded("Fire", in: client.recorder, since: recorderMark)
    XCTAssertNotNil(
      text.range(of: "Message Successfully Published at: [0-9]+", options: .regularExpression),
      "Publish: fire did not print a timetoken. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_Signal_TextMessage_DeliversSignalToSubscriber() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    let subscription = pubnub.channel("my-channel").subscription()
    let connected = docsExpectConnected(pubnub, channels: ["my-channel"])
    let signalled = XCTestExpectation(description: "signal received on my-channel")
    signalled.assertForOverFulfill = false
    var received: PubNubMessage?
    subscription.onSignal = { message in
      received = message
      signalled.fulfill()
    }

    // Act
    subscription.subscribe()
    wait(for: [connected], timeout: 15)
    let recorderMark = client.recorder.mark()
    // snippet.signal
    // Send a signal to a channel
    pubnub.signal(
      channel: "my-channel",
      message: "Hello from PubNub Swift SDK",
      customMessageType: "text-message-signalled"
    ) { result in
      switch result {
      case let .success(timetoken):
        print("Message Successfully Published at: \(timetoken)")
      case let .failure(error):
        print("Failed Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    wait(for: [signalled], timeout: 15)
    docsAssertRecorded("Signal", in: client.recorder, since: recorderMark)
    XCTAssertEqual(received?.payload.codableValue.stringOptional, "Hello from PubNub Swift SDK")
    XCTAssertEqual(received?.customMessageType, "text-message-signalled")
  }

  /// Reads the message history of `channel` until `accept` holds for its messages, and returns them.
  private func storedMessages(
    on channel: String,
    in pubnub: PubNub,
    _ description: String,
    accept: @escaping ([PubNubMessage]) -> Bool
  ) -> [PubNubMessage]? {
    let history = docsEventually(
      description,
      read: { done in pubnub.fetchMessageHistory(for: [channel], includeCustomMessageType: true) { done($0) } },
      accept: { accept($0.messagesByChannel[channel] ?? []) }
    )
    return history?.messagesByChannel[channel]
  }
}

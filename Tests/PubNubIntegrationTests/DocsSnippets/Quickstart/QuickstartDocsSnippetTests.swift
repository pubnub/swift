//
//  QuickstartDocsSnippetTests.swift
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

/// Live tests for the quickstart samples in the Swift quickstart on the docs site.
///
/// The initialize sample is file scope in `QuickstartDocsSnippetDeclarations.swift`, with `YOUR_*` placeholders. The test
/// checks the placeholders, then publishes once through a live copy of that configuration.
/// The publish sample and the subscribe sample share one test. The subscriber prints the message the publish sample sends
/// when the client connects. The run sample ends in `RunLoop.main.run()`, which never returns, so it is compile-only.
final class QuickstartDocsSnippetTests: XCTestCase {
  func test_QuickstartInitialize_PlaceholderConfiguration_PublishesThroughLiveCopy() throws {
    // Arrange
    let live = try docsLiveCopy(of: pubnub.configuration, role: .open)
    docsCleanUpAfterTest("Publish: message history of quickstart-channel") { done in
      live.pubnub.deleteMessageHistory(from: "quickstart-channel") { done($0) }
    }

    // Act
    let recorderMark = live.recorder.mark()
    let timetoken = docsSetUp("Publish: the live copy of the quickstart configuration", retry: .nonIdempotent) { done in
      live.pubnub.publish(channel: "quickstart-channel", message: "Hello, PubNub!") { done($0) }
    }

    // Assert
    XCTAssertEqual(pubnub.configuration.publishKey, "YOUR_PUBLISH_KEY")
    XCTAssertEqual(pubnub.configuration.subscribeKey, "YOUR_SUBSCRIBE_KEY")
    XCTAssertEqual(pubnub.configuration.userId, "YOUR_USER_ID")
    XCTAssertNotNil(timetoken)
    docsAssertRecorded("Publish", in: live.recorder, since: recorderMark)
  }

  func test_QuickstartPublishAndQuickstartSubscribe_ConnectedSubscriber_PrintsReceivedMessage() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("Publish: message history of quickstart-channel") { done in
      pubnub.deleteMessageHistory(from: "quickstart-channel") { done($0) }
    }
    let capture = docsCaptureStdout()
    let connected = docsExpectConnected(pubnub, channels: ["quickstart-channel"])

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.quickstart-publish
    func publishMessage() {
        pubnub.publish(channel: "quickstart-channel", message: ["text": "Hello, PubNub!"]) { result in
            if case let .failure(error) = result {
                print("Publish failed: \(error.localizedDescription)")
            }
        }
    }
    // snippet.end
    // snippet.quickstart-subscribe
    let subscription = pubnub.channel("quickstart-channel").subscription()

    subscription.onMessage = { message in
        if let text = message.payload[rawValue: "text"] as? String {
            print("Message received: \(text)")
        }
    }

    pubnub.onConnectionStateChange = { newStatus in
        if case .connected = newStatus {
            publishMessage()
        }
    }

    subscription.subscribe()
    // snippet.end

    // Assert
    wait(for: [connected], timeout: 15)
    docsWaitForPrint(containing: "Message received: Hello, PubNub!", in: capture)
    let text = capture.stop()
    docsAssertRecorded("Publish", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("Message received: Hello, PubNub!"),
      "Quickstart: the subscriber did not print the published message. Captured: \(DocsRedact.redact(text))"
    )
  }

  // lint: compile-only RunLoop.main.run() never returns, so the region is compiled and no test calls this function
  /// Compile-only: the region ends in `RunLoop.main.run()`, which never returns. No test calls this function.
  private func compileOnlyRunQuickstart() {
    // snippet.quickstart-run
    RunLoop.main.run()
    // snippet.end
  }
}

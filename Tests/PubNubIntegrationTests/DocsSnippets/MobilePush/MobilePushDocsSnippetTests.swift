//
//  MobilePushDocsSnippetTests.swift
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
import PubNubSDK
import XCTest

/// Live tests for the push samples in `Snippets/Push/push-notifications.swift`.
///
/// Each test registers the fixed test device token on `channelSwift`, and removes it when the test ends.
final class MobilePushDocsSnippetTests: XCTestCase {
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
    let timetoken = docsSetUp("Time: the live copy of the sample's configuration") { done in
      live.pubnub.time { done($0) }
    }
    XCTAssertNotNil(timetoken)
    docsAssertRecorded("Time", in: live.recorder)
  }

  func test_AddAPNSDevicesOnChannels_ChannelSwift_EnablesPushOnChannel() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("MobilePush: APNS2 device registrations of the test token") { done in
      pubnub.removeAllAPNSPushDevice(for: Data([0x01, 0x02, 0x03, 0x04]), on: "com.app.bundle", environment: .production) { done($0) }
    }
    let capture = docsCaptureStdout()
    let requests = client.recorder.records(named: "Push").count

    // Act
    // snippet.add-apns-devices-on-channels
    // Enable APNS push notifications for a device on a provided channel
    pubnub.addAPNSDevicesOnChannels(
      ["channelSwift"],
      device: Data([0x01, 0x02, 0x03, 0x04]), // Replace with actual device token
      on: "com.app.bundle",
      environment: .production
    ) { result in
      switch result {
      case let .success(channels):
        print("The list of channels added for push: \(channels)")
      case let .failure(error):
        print("Failed Push List Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The list of channels added for push", in: capture)
    let text = capture.stop()

    docsAssertRecorded("Push", in: client.recorder, count: requests + 1)
    XCTAssertTrue(text.contains("channelSwift"), "MobilePush: the sample printed no channel. Captured: \(DocsRedact.redact(text))")
    _ = docsSettled(
      "MobilePush: the APNS device is on channelSwift",
      read: { done in
        pubnub.listAPNSPushChannelRegistrations(for: Data([0x01, 0x02, 0x03, 0x04]), on: "com.app.bundle", environment: .production) { done($0) }
      },
      accept: { $0 == ["channelSwift"] }
    )
  }

  func test_ListAPNSPushChannelRegistrations_EnabledChannel_PrintsChannel() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("MobilePush: APNS2 device registrations of the test token") { done in
      pubnub.removeAllAPNSPushDevice(for: Data([0x01, 0x02, 0x03, 0x04]), on: "com.app.bundle", environment: .production) { done($0) }
    }
    docsSetUp("MobilePush: enable APNS push for channelSwift") { done in
      pubnub.addAPNSDevicesOnChannels(["channelSwift"], device: Data([0x01, 0x02, 0x03, 0x04]), on: "com.app.bundle", environment: .production) { done($0) }
    }
    _ = docsSettled(
      "MobilePush: the APNS device is on channelSwift",
      read: { done in
        pubnub.listAPNSPushChannelRegistrations(for: Data([0x01, 0x02, 0x03, 0x04]), on: "com.app.bundle", environment: .production) { done($0) }
      },
      accept: { $0 == ["channelSwift"] }
    )

    let capture = docsCaptureStdout()
    let requests = client.recorder.records(named: "Push").count

    // Act
    // snippet.list-apns-push-channel-registrations
    // Retrieve all channels on which APNS push notification has been enabled using specified device token and topic
    pubnub.listAPNSPushChannelRegistrations(
      for: Data([0x01, 0x02, 0x03, 0x04]), // Replace with actual device token
      on: "com.app.bundle",
      environment: .production
    ) { result in
      switch result {
      case let .success(channels):
        print("The list of channels enabled for push: \(channels)")
      case let .failure(error):
        print("Failed Push List Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The list of channels enabled for push", in: capture)
    let text = capture.stop()

    docsAssertRecorded("Push", in: client.recorder, count: requests + 1)
    XCTAssertTrue(text.contains("channelSwift"), "MobilePush: the sample printed no channel. Captured: \(DocsRedact.redact(text))")
  }

  func test_RemoveAPNSDevicesOnChannels_EnabledChannel_DisablesPushOnChannel() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("MobilePush: APNS2 device registrations of the test token") { done in
      pubnub.removeAllAPNSPushDevice(for: Data([0x01, 0x02, 0x03, 0x04]), on: "com.app.bundle", environment: .production) { done($0) }
    }
    docsSetUp("MobilePush: enable APNS push for channelSwift") { done in
      pubnub.addAPNSDevicesOnChannels(["channelSwift"], device: Data([0x01, 0x02, 0x03, 0x04]), on: "com.app.bundle", environment: .production) { done($0) }
    }
    _ = docsSettled(
      "MobilePush: the APNS device is on channelSwift",
      read: { done in
        pubnub.listAPNSPushChannelRegistrations(for: Data([0x01, 0x02, 0x03, 0x04]), on: "com.app.bundle", environment: .production) { done($0) }
      },
      accept: { $0 == ["channelSwift"] }
    )

    let capture = docsCaptureStdout()
    let requests = client.recorder.records(named: "Push").count

    // Act
    // snippet.remove-apns-devices-on-channels
    // Disable APNS push notifications for a device on a provided channel
    pubnub.removeAPNSDevicesOnChannels(
      ["channelSwift"],
      device: Data([0x01, 0x02, 0x03, 0x04]), // Replace with actual device token
      on: "com.app.bundle",
      environment: .production
    ) { result in
      switch result {
      case let .success(channels):
        print("The list of channels disabled for push: \(channels)")
      case let .failure(error):
        print("Failed Push List Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The list of channels disabled for push", in: capture)
    let text = capture.stop()

    docsAssertRecorded("Push", in: client.recorder, count: requests + 1)
    XCTAssertTrue(text.contains("channelSwift"), "MobilePush: the sample printed no channel. Captured: \(DocsRedact.redact(text))")
    let remaining = docsSettled(
      "MobilePush: the APNS device is on no channel",
      read: { done in
        pubnub.listAPNSPushChannelRegistrations(for: Data([0x01, 0x02, 0x03, 0x04]), on: "com.app.bundle", environment: .production) { done($0) }
      },
      accept: { $0.isEmpty }
    )
    XCTAssertEqual(remaining, [])
  }

  func test_RemoveAllAPNSPushDevice_EnabledChannel_RemovesDevice() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("MobilePush: APNS2 device registrations of the test token") { done in
      pubnub.removeAllAPNSPushDevice(for: Data([0x01, 0x02, 0x03, 0x04]), on: "com.app.bundle", environment: .production) { done($0) }
    }
    docsSetUp("MobilePush: enable APNS push for channelSwift") { done in
      pubnub.addAPNSDevicesOnChannels(["channelSwift"], device: Data([0x01, 0x02, 0x03, 0x04]), on: "com.app.bundle", environment: .production) { done($0) }
    }
    _ = docsSettled(
      "MobilePush: the APNS device is on channelSwift",
      read: { done in
        pubnub.listAPNSPushChannelRegistrations(for: Data([0x01, 0x02, 0x03, 0x04]), on: "com.app.bundle", environment: .production) { done($0) }
      },
      accept: { $0 == ["channelSwift"] }
    )

    let capture = docsCaptureStdout()
    let requests = client.recorder.records(named: "Push").count

    // Act
    // snippet.remove-all-apns-push-device
    // Disable APNS push notifications for a device on all channels
    pubnub.removeAllAPNSPushDevice(
      for: Data([0x01, 0x02, 0x03, 0x04]), // Replace with actual device token
      on: "com.app.bundle",
      environment: .production
    ) { result in
      switch result {
      case .success:
        print("All channels have been removed for the device token.")
      case let .failure(error):
        print("Failed Push List Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "All channels have been removed for the device token.", in: capture)
    let text = capture.stop()

    docsAssertRecorded("Push", in: client.recorder, count: requests + 1)
    XCTAssertTrue(text.contains("All channels have been removed"), "MobilePush: no removal confirmation. Captured: \(DocsRedact.redact(text))")
    let remaining = docsSettled(
      "MobilePush: the APNS device has no channels",
      read: { done in
        pubnub.listAPNSPushChannelRegistrations(for: Data([0x01, 0x02, 0x03, 0x04]), on: "com.app.bundle", environment: .production) { done($0) }
      },
      accept: { $0.isEmpty }
    )
    XCTAssertEqual(remaining, [])
  }

  func test_AddPushChannelRegistrations_ChannelSwift_EnablesPushOnChannel() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("MobilePush: legacy push registrations of the test token") { done in
      pubnub.removeAllPushChannelRegistrations(for: Data([0x01, 0x02, 0x03, 0x04])) { done($0) }
    }
    let capture = docsCaptureStdout()
    let requests = client.recorder.records(named: "Push").count

    // Act
    // snippet.add-push-channels-registrations
    // Add push notification functionality on provided set of channels
    pubnub.addPushChannelRegistrations(
      ["channelSwift"],
      for: Data([0x01, 0x02, 0x03, 0x04]) // Replace with actual device token
    ) { result in
      switch result {
      case let .success(channels):
        print("The list of channels added for push: \(channels)")
      case let .failure(error):
        print("Failed Push Modification Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The list of channels added for push", in: capture)
    let text = capture.stop()

    docsAssertRecorded("Push", in: client.recorder, count: requests + 1)
    XCTAssertTrue(text.contains("channelSwift"), "MobilePush: the sample printed no channel. Captured: \(DocsRedact.redact(text))")
    _ = docsSettled(
      "MobilePush: the device is on channelSwift",
      read: { done in pubnub.listPushChannelRegistrations(for: Data([0x01, 0x02, 0x03, 0x04])) { done($0) } },
      accept: { $0 == ["channelSwift"] }
    )
  }

  func test_ListPushChannelRegistrations_EnabledChannel_PrintsChannel() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("MobilePush: legacy push registrations of the test token") { done in
      pubnub.removeAllPushChannelRegistrations(for: Data([0x01, 0x02, 0x03, 0x04])) { done($0) }
    }
    docsSetUp("MobilePush: enable push for channelSwift") { done in
      pubnub.addPushChannelRegistrations(["channelSwift"], for: Data([0x01, 0x02, 0x03, 0x04])) { done($0) }
    }
    _ = docsSettled(
      "MobilePush: the device is on channelSwift",
      read: { done in pubnub.listPushChannelRegistrations(for: Data([0x01, 0x02, 0x03, 0x04])) { done($0) } },
      accept: { $0 == ["channelSwift"] }
    )

    let capture = docsCaptureStdout()
    let requests = client.recorder.records(named: "Push").count

    // Act
    // snippet.list-push-channels-registrations
    // Retrieve all channels on which push notification has been enabled using specified device token
    pubnub.listPushChannelRegistrations(
      for: Data([0x01, 0x02, 0x03, 0x04]) // Replace with actual device token
    ) { result in
      switch result {
      case let .success(channels):
        print("The list of channels enabled for push: \(channels)")
      case let .failure(error):
        print("Failed Push List Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The list of channels enabled for push", in: capture)
    let text = capture.stop()

    docsAssertRecorded("Push", in: client.recorder, count: requests + 1)
    XCTAssertTrue(text.contains("channelSwift"), "MobilePush: the sample printed no channel. Captured: \(DocsRedact.redact(text))")
  }

  func test_RemovePushChannelRegistrations_EnabledChannel_DisablesPushOnChannel() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("MobilePush: legacy push registrations of the test token") { done in
      pubnub.removeAllPushChannelRegistrations(for: Data([0x01, 0x02, 0x03, 0x04])) { done($0) }
    }
    docsSetUp("MobilePush: enable push for channelSwift") { done in
      pubnub.addPushChannelRegistrations(["channelSwift"], for: Data([0x01, 0x02, 0x03, 0x04])) { done($0) }
    }
    _ = docsSettled(
      "MobilePush: the device is on channelSwift",
      read: { done in pubnub.listPushChannelRegistrations(for: Data([0x01, 0x02, 0x03, 0x04])) { done($0) } },
      accept: { $0 == ["channelSwift"] }
    )

    let capture = docsCaptureStdout()
    let requests = client.recorder.records(named: "Push").count

    // Act
    // snippet.remove-push-channel-registrations
    // Remove push notification functionality on provided set of channels
    pubnub.removePushChannelRegistrations(
      ["channelSwift"],
      for: Data([0x01, 0x02, 0x03, 0x04]) // Replace with actual device token
    ) { result in
      switch result {
      case let .success(channels):
        print("The list of channels disabled for push: \(channels)")
      case let .failure(error):
        print("Failed Push Modification Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The list of channels disabled for push", in: capture)
    let text = capture.stop()

    docsAssertRecorded("Push", in: client.recorder, count: requests + 1)
    XCTAssertTrue(text.contains("channelSwift"), "MobilePush: the sample printed no channel. Captured: \(DocsRedact.redact(text))")
    let remaining = docsSettled(
      "MobilePush: the device is on no channel",
      read: { done in pubnub.listPushChannelRegistrations(for: Data([0x01, 0x02, 0x03, 0x04])) { done($0) } },
      accept: { $0.isEmpty }
    )
    XCTAssertEqual(remaining, [])
  }

  func test_RemoveAllPushChannelRegistrations_EnabledChannel_RemovesDevice() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("MobilePush: legacy push registrations of the test token") { done in
      pubnub.removeAllPushChannelRegistrations(for: Data([0x01, 0x02, 0x03, 0x04])) { done($0) }
    }
    docsSetUp("MobilePush: enable push for channelSwift") { done in
      pubnub.addPushChannelRegistrations(["channelSwift"], for: Data([0x01, 0x02, 0x03, 0x04])) { done($0) }
    }
    _ = docsSettled(
      "MobilePush: the device is on channelSwift",
      read: { done in pubnub.listPushChannelRegistrations(for: Data([0x01, 0x02, 0x03, 0x04])) { done($0) } },
      accept: { $0 == ["channelSwift"] }
    )

    let capture = docsCaptureStdout()
    let requests = client.recorder.records(named: "Push").count

    // Act
    // snippet.remove-all-push-channel-registrations
    // Remove push notification functionality on all channels
    pubnub.removeAllPushChannelRegistrations(
      for: Data([0x01, 0x02, 0x03, 0x04]) // Replace with actual device token
    ) { result in
      switch result {
      case .success:
        print("All channels have been removed for the device token.")
      case let .failure(error):
        print("Failed Push Deletion Response: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "All channels have been removed for the device token.", in: capture)
    let text = capture.stop()

    docsAssertRecorded("Push", in: client.recorder, count: requests + 1)
    XCTAssertTrue(text.contains("All channels have been removed"), "MobilePush: no removal confirmation. Captured: \(DocsRedact.redact(text))")
    let remaining = docsSettled(
      "MobilePush: the device has no channels",
      read: { done in pubnub.listPushChannelRegistrations(for: Data([0x01, 0x02, 0x03, 0x04])) { done($0) } },
      accept: { $0.isEmpty }
    )
    XCTAssertEqual(remaining, [])
  }

  // lint: compile-only needs a real device token from the app's push registration, so no lane calls it
  /// Compile-only: nothing runs this helper.
  private func compileOnlyManagePushChannelRegistrations(pubnub: PubNub, deviceToken: Data) {
    // snippet.manage-push-channel-registrations
    // deviceToken comes from the app's push registration: the Data iOS passes to
    // application(_:didRegisterForRemoteNotificationsWithDeviceToken:)
    pubnub.managePushChannelRegistrations(
      byRemoving: ["old_channel"],
      thenAdding: ["my_channel"],
      for: deviceToken
    ) { result in
      switch result {
      case let .success(changes):
        print("The channels added for push: \(changes.added)")
        print("The channels removed from push: \(changes.removed)")
      case let .failure(error):
        print("Push channel registration failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end
  }

  // lint: compile-only needs a real device token and the app's bundle identifier, so no lane calls it
  /// Compile-only: nothing runs this helper.
  private func compileOnlyManageAPNSDevicesOnChannels(pubnub: PubNub, deviceToken: Data) {
    // snippet.manage-apns-devices-on-channels
    // deviceToken comes from the app's push registration: the Data iOS passes to
    // application(_:didRegisterForRemoteNotificationsWithDeviceToken:)
    pubnub.manageAPNSDevicesOnChannels(
      byRemoving: ["old_channel"],
      thenAdding: ["my_channel"],
      device: deviceToken,
      on: "com.example.chat", // Your app's bundle identifier
      environment: .production
    ) { result in
      switch result {
      case let .success(changes):
        print("The channels added for APNs: \(changes.added)")
        print("The channels removed from APNs: \(changes.removed)")
      case let .failure(error):
        print("APNs channel registration failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end
  }
}

// swiftlint:enable line_length

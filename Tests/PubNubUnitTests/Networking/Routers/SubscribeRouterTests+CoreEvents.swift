//
//  SubscribeRouterTests+CoreEvents.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import XCTest
@testable import PubNubSDK

// MARK: - Message Response

extension SubscribeRouterTests {
  func test_Subscribe_WithMessageEvent_ReceivesExpectedMessage() throws {
    let event = try decodeEvent(from: "subscription_message_success")
    let message = try XCTUnwrap(event.message)

    XCTAssertEqual(message.channel, testChannel)
    XCTAssertEqual(message.payload.stringOptional, "Test Message")
  }
}

// MARK: - Signal Response

extension SubscribeRouterTests {
  func test_Subscribe_WithSignalEvent_ReceivesExpectedSignal() throws {
    let event = try decodeEvent(from: "subscription_signal_success")
    let signal = try XCTUnwrap(event.signal)

    XCTAssertEqual(signal.channel, testChannel)
    XCTAssertEqual(signal.publisher, "TestUser")
    XCTAssertEqual(signal.payload.stringOptional, "Test Signal")
  }
}

// MARK: - Presence Response

extension SubscribeRouterTests {
  func test_Subscribe_WithPresenceEvent_ReceivesJoinAndLeaveActions() throws {
    let event = try decodeEvent(from: "subscription_presence_success")
    let presence = try XCTUnwrap(event.presence)

    XCTAssertEqual(presence.channel, testChannel)
    XCTAssertEqual(presence.actions, [
      .join(uuids: ["db9c5e39-7c95-40f5-8d71-125765b6f561", "vqwqvae39-7c95-40f5-8d71-25234165142"]),
      .leave(uuids: ["234vq2343-7c95-40f5-8d71-125765b6f561", "42vvsge39-7c95-40f5-8d71-25234165142"])
    ])
  }

  func test_Subscribe_WithSingleUserJoin_ReportsJoinEventAction() throws {
    let payload = presencePayload(["action": "join", "timestamp": 1_591_737_604, "occupancy": 2, "uuid": "user-a"])

    let presence = try XCTUnwrap(payload.asPubNubEvent()?.presence)

    XCTAssertEqual(presence.eventAction, .join)
    XCTAssertEqual(presence.actions, [.join(uuids: ["user-a"])])
  }

  func test_Subscribe_WithSingleUserLeave_ReportsLeaveEventAction() throws {
    let payload = presencePayload(["action": "leave", "timestamp": 1_591_737_604, "occupancy": 1, "uuid": "user-a"])

    let presence = try XCTUnwrap(payload.asPubNubEvent()?.presence)

    XCTAssertEqual(presence.eventAction, .leave)
    XCTAssertEqual(presence.actions, [.leave(uuids: ["user-a"])])
  }

  func test_Subscribe_WithSingleUserTimeout_ReportsTimeoutEventAction() throws {
    let payload = presencePayload(["action": "timeout", "timestamp": 1_591_737_604, "occupancy": 1, "uuid": "user-a"])

    let presence = try XCTUnwrap(payload.asPubNubEvent()?.presence)

    XCTAssertEqual(presence.eventAction, .timeout)
    XCTAssertEqual(presence.actions, [.timeout(uuids: ["user-a"])])
  }

  func test_Subscribe_WithStateChange_ReportsStateChangeEventAction() throws {
    let payload = presencePayload([
      "action": "state-change", "timestamp": 1_591_737_604, "occupancy": 1, "uuid": "user-a", "data": ["mood": "happy"]
    ])

    let presence = try XCTUnwrap(payload.asPubNubEvent()?.presence)

    XCTAssertEqual(presence.eventAction, .stateChange)
    XCTAssertEqual(presence.actions, [.stateChange(uuid: "user-a", state: ["mood": "happy"])])
  }

  func test_Subscribe_WithOneUserIntervalJoin_ReportsIntervalEventAction() throws {
    let payload = presencePayload(["action": "interval", "timestamp": 1_591_737_604, "occupancy": 2, "join": ["user-a"]])

    let presence = try XCTUnwrap(payload.asPubNubEvent()?.presence)

    // Same `actions` as a single-user join: only `eventAction` tells them apart
    XCTAssertEqual(presence.eventAction, .interval)
    XCTAssertEqual(presence.actions, [.join(uuids: ["user-a"])])
  }

  func test_Subscribe_WithOneUserIntervalLeave_ReportsIntervalEventAction() throws {
    let payload = presencePayload(["action": "interval", "timestamp": 1_591_737_604, "occupancy": 1, "leave": ["user-a"]])

    let presence = try XCTUnwrap(payload.asPubNubEvent()?.presence)

    XCTAssertEqual(presence.eventAction, .interval)
    XCTAssertEqual(presence.actions, [.leave(uuids: ["user-a"])])
  }

  func test_Subscribe_WithOneUserIntervalTimeout_ReportsIntervalEventAction() throws {
    let event = try decodeEvent(from: "subscription_presence_interval")

    let presence = try XCTUnwrap(event.presence)

    XCTAssertEqual(presence.eventAction, .interval)
    XCTAssertEqual(presence.actions, [.timeout(uuids: ["otherSub"])])
  }

  func test_Subscribe_WithHereNowRefreshInterval_ReportsIntervalEventActionWithoutActions() throws {
    let payload = presencePayload([
      "action": "interval", "timestamp": 1_591_737_604, "occupancy": 120, "here_now_refresh": true
    ])

    let presence = try XCTUnwrap(payload.asPubNubEvent()?.presence)

    XCTAssertEqual(presence.eventAction, .interval)
    XCTAssertTrue(presence.refreshHereNow)
    XCTAssertEqual(presence.actions, [])
  }
}

// MARK: - Unrecognized Message Types

extension SubscribeRouterTests {
  func test_Subscribe_WithUnrecognizedMessageType_DropsMessageAndKeepsRestOfBatch() throws {
    let response = try decodeSubscribeResponse(from: "subscription_unknownMessageType_success")

    XCTAssertEqual(response.messages.map { $0.messageType }, [.message, .signal])
    XCTAssertEqual(response.messages.map { $0.payload.stringOptional }, ["Test Message", "Test Signal"])
    XCTAssertEqual(response.cursor, SubscribeCursor(timetoken: 15_614_817_397_807_903, region: 2))
  }

  func test_Subscribe_WithMissingMessageType_InfersTypeFromChannel() throws {
    let response = try decodeSubscribeResponse(from: "subscription_mixed_success")

    // The first message of the batch omits `e` entirely, and the last one arrives on a presence channel without `e`
    XCTAssertEqual(response.messages.map { $0.messageType }, [.message, .signal, .presence])
  }

  func test_Subscribe_WithUnrecognizedMessageType_EmitsNoMessageEvent() throws {
    let messageExpect = XCTestExpectation(description: "Message Event")
    messageExpect.assertForOverFulfill = true
    messageExpect.expectedFulfillmentCount = 1

    let mockResponses = [
      "subscription_handshake_success",
      "subscription_unknownMessageType_success",
      "cancelled"
    ]
    let container = DependencyContainer(configuration: config).register(
      value: try XCTUnwrap(MockURLSession.mockSession(for: mockResponses).session),
      forKey: HTTPSubscribeSessionDependencyKey.self
    )

    let pubnub = PubNub(container: container)
    let listener = SubscriptionListener()

    // Unrecognized message types would otherwise be delivered as regular messages,
    // over-fulfilling this expectation
    listener.didReceiveMessage = { [weak self, unowned pubnub] message in
      XCTAssertEqual(message.channel, self?.testChannel)
      XCTAssertEqual(message.payload.stringOptional, "Test Message")
      pubnub.unsubscribeAll()
      messageExpect.fulfill()
    }

    pubnub.add(listener)
    pubnub.subscribe(to: [testChannel])

    defer { listener.cancel() }
    wait(for: [messageExpect], timeout: 1.0)
  }
}

// MARK: Helpers

private extension SubscribeRouterTests {
  func presencePayload(_ presence: [String: Any]) -> SubscribeMessagePayload {
    generateMessage(with: .presence, channel: "\(testChannel)-pnpres", payload: AnyJSON(presence))
  }
}

private extension PubNubEvent {

  var signal: PubNubMessage? {
    guard case let .signalReceived(s) = self else { return nil }
    return s
  }

  var presence: PubNubPresenceChange? {
    guard case let .presenceChanged(p) = self else { return nil }
    return p
  }
}

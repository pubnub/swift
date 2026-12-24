//
//  PresenceChangeMappingTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import XCTest
@testable import PubNubSDK

final class PresenceChangeMappingTests: XCTestCase {
  // MARK: - Transcoding

  func test_Transcode_FromConformerWithEventAction_KeepsEventAction() throws {
    let custom = StubPresenceChangeWithEventAction(actions: [.join(uuids: ["user-a"])], eventAction: .interval)

    let base: PubNubPresenceChangeBase = try custom.transcode()

    XCTAssertEqual(base.eventAction, .interval)
    XCTAssertEqual(base.actions, [.join(uuids: ["user-a"])])
  }

  func test_Transcode_FromConformerWithoutEventAction_ReportsNilEventAction() throws {
    let custom = StubPresenceChange(actions: [.join(uuids: ["user-a"])])

    let base: PubNubPresenceChangeBase = try custom.transcode()

    XCTAssertNil(base.eventAction)
  }

  func test_InitFromOther_WithBaseChange_KeepsEventAction() throws {
    let original = PubNubPresenceChangeBase(
      actions: [.leave(uuids: ["user-a"])], eventAction: .interval,
      occupancy: 1, timetoken: 15_917_376_047_002_528, refreshHereNow: false, channel: "channel"
    )

    let copy = try PubNubPresenceChangeBase(from: original)

    XCTAssertEqual(copy, original)
  }

  func test_Init_WithoutEventAction_ReportsNilEventAction() {
    let change = PubNubPresenceChangeBase(
      actions: [.join(uuids: ["user-a"])],
      occupancy: 1, timetoken: 15_917_376_047_002_528, refreshHereNow: false, channel: "channel"
    )

    XCTAssertNil(change.eventAction)
  }

  // MARK: - KMP Bridge

  func test_KMPPresenceChange_WithIntervalJoinAndLeave_EmitsOneIntervalEvent() throws {
    let change = PubNubPresenceChangeBase(
      actions: [.join(uuids: ["user-a", "user-b"]), .leave(uuids: ["user-c"])], eventAction: .interval,
      occupancy: 2, timetoken: 15_917_376_047_002_528, refreshHereNow: false, channel: "channel"
    )

    let events = KMPPresenceChange.from(change: change)

    let event = try XCTUnwrap(events.first)
    XCTAssertEqual(events.count, 1)
    XCTAssertEqual(event.event, "interval")
    XCTAssertNil(event.uuid)
    XCTAssertEqual(event.join, ["user-a", "user-b"])
    XCTAssertEqual(event.leave, ["user-c"])
    XCTAssertEqual(event.timeout, [])
    XCTAssertEqual(event.refreshHereNow, false)
  }

  func test_KMPPresenceChange_WithHereNowRefreshInterval_EmitsIntervalEventWithEmptyLists() throws {
    let change = PubNubPresenceChangeBase(
      actions: [], eventAction: .interval,
      occupancy: 120, timetoken: 15_917_376_047_002_528, refreshHereNow: true, channel: "channel"
    )

    let events = KMPPresenceChange.from(change: change)

    let event = try XCTUnwrap(events.first)
    XCTAssertEqual(events.count, 1)
    XCTAssertEqual(event.event, "interval")
    XCTAssertEqual(event.refreshHereNow, true)
    XCTAssertEqual(event.occupancy, 120)
    XCTAssertEqual(event.join, [])
    XCTAssertEqual(event.leave, [])
    XCTAssertEqual(event.timeout, [])
  }

  func test_KMPPresenceChange_WithSingleUserJoin_EmitsJoinEvent() throws {
    let change = PubNubPresenceChangeBase(
      actions: [.join(uuids: ["user-a"])], eventAction: .join,
      occupancy: 2, timetoken: 15_917_376_047_002_528, refreshHereNow: false, channel: "channel"
    )

    let events = KMPPresenceChange.from(change: change)

    let event = try XCTUnwrap(events.first)
    XCTAssertEqual(events.count, 1)
    XCTAssertEqual(event.event, "join")
    XCTAssertEqual(event.uuid, "user-a")
    XCTAssertEqual(event.join, ["user-a"])
  }
}

// MARK: - Test Doubles

private struct StubPresenceChange: PubNubPresenceChange {
  var actions: [PubNubPresenceChangeAction]
  var occupancy: Int = 1
  var timetoken: Timetoken = 15_917_376_047_002_528
  var refreshHereNow: Bool = false
  var channel: String = "channel"
  var subscription: String?
  var published: Timetoken?
  var metadata: JSONCodable?

  init(actions: [PubNubPresenceChangeAction]) {
    self.actions = actions
  }

  init(from other: PubNubPresenceChange) throws {
    self.init(actions: other.actions)
  }
}

private struct StubPresenceChangeWithEventAction: PubNubPresenceChange {
  var actions: [PubNubPresenceChangeAction]
  var eventAction: PubNubPresenceEventAction?
  var occupancy: Int = 1
  var timetoken: Timetoken = 15_917_376_047_002_528
  var refreshHereNow: Bool = false
  var channel: String = "channel"
  var subscription: String?
  var published: Timetoken?
  var metadata: JSONCodable?

  init(actions: [PubNubPresenceChangeAction], eventAction: PubNubPresenceEventAction?) {
    self.actions = actions
    self.eventAction = eventAction
  }

  init(from other: PubNubPresenceChange) throws {
    self.init(actions: other.actions, eventAction: other.eventAction)
  }
}

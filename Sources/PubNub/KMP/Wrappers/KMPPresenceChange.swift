//
//  PubNubPresenceChangeObjC.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//
// IMPORTANT NOTE FOR DEVELOPERS USING THIS SDK
//
// All public symbols in this file are intended to allow interoperation with Kotlin Multiplatform for other PubNub frameworks.
// While these symbols are public, they are intended strictly for internal usage.
//
// External developers should refrain from directly using these symbols in their code, as their implementation details
// may change in future versions of the framework, potentially leading to breaking changes.

import Foundation

@objc
public class KMPPresenceChange: NSObject {
  @objc public let event: String?
  @objc public let uuid: String?
  @objc public let occupancy: NSNumber?
  @objc public let state: KMPAnyJSON?
  @objc public let channel: String?
  @objc public let subscription: String?
  @objc public let timetoken: NSNumber?
  @objc public let join: [String]?
  @objc public let leave: [String]?
  @objc public let timeout: [String]?
  @objc public let refreshHereNow: NSNumber?
  @objc public let userMetadata: KMPAnyJSON?

  static func from(change: PubNubPresenceChange) -> [KMPPresenceChange] {
    // An interval is delivered as one event that carries all its lists, even when they are empty
    // (`here_now_refresh`), matching how the Kotlin SDK reports it on other platforms
    if change.eventAction == .interval {
      return [KMPPresenceChange(intervalChange: change)]
    }
    return change.actions.map { KMPPresenceChange(change: change, action: $0) }
  }

  private init(intervalChange change: PubNubPresenceChange) {
    occupancy = NSNumber(value: change.occupancy)
    channel = change.channel
    subscription = change.subscription
    timetoken = NSNumber(value: change.timetoken)
    refreshHereNow = NSNumber(value: change.refreshHereNow)
    userMetadata = if let value = change.metadata?.rawValue { KMPAnyJSON(value) } else { nil }
    event = PubNubPresenceEventAction.interval.rawValue
    uuid = nil
    state = nil
    join = change.actions.flatMap { $0[case: PubNubPresenceChangeAction.join] ?? [] }
    leave = change.actions.flatMap { $0[case: PubNubPresenceChangeAction.leave] ?? [] }
    timeout = change.actions.flatMap { $0[case: PubNubPresenceChangeAction.timeout] ?? [] }
  }

  private init(change: PubNubPresenceChange, action: PubNubPresenceChangeAction) {
    occupancy = NSNumber(value: change.occupancy)
    channel = change.channel
    subscription = change.subscription
    timetoken = NSNumber(value: change.timetoken)
    refreshHereNow = NSNumber(value: change.refreshHereNow)
    userMetadata = if let value = change.metadata?.rawValue { KMPAnyJSON(value) } else { nil }

    switch action {
    case .join(let uuids):
      event = "join"
      join = uuids
      uuid = uuids.first
      state = nil
      leave = nil
      timeout = nil
    case .leave(let uuids):
      event = "leave"
      leave = uuids
      uuid = uuids.first
      state = nil
      join = nil
      timeout = nil
    case let .stateChange(affectedUUID, newState):
      event = "state-change"
      state = KMPAnyJSON(newState.codableValue)
      uuid = affectedUUID
      join = nil
      leave = nil
      timeout = nil
    case .timeout(let uuids):
      event = "timeout"
      timeout = uuids
      uuid = uuids.first
      state = nil
      join = nil
      leave = nil
    }
  }
}

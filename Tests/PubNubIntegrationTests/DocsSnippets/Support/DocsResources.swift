//
//  DocsResources.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

/// Every literal resource name the docs snippet tests touch, per role and kind. Data only (R7).
///
/// The janitor cleans exactly these names and nothing else. It never lists and deletes by pattern.
/// The marker lint fails when a region uses a literal channel, group, user or object id that is not listed here.
/// Add a name in the same change as the test that uses it. Each area adds its names in an extension
/// in its own file (`DocsResources+<Area>.swift`), so parallel worktrees merge without conflicts.
/// One App Context area of a role. Each area file contributes its literal resources.
struct DocsArea {
  let area: String
  let role: DocsRole
  let resources: DocsResourceSet
}

/// One push registration to remove: device token in hex, push type (apns, apns2 or fcm), APNs topic.
struct DocsPushDevice {
  let token: String
  let type: String
  let topic: String?
  /// APNs environment, `development` or `production`. Nil for push types without one.
  let environment: String?
}

struct DocsResourceSet {
  var channels: [String] = []
  var channelGroups: [String] = []
  var userMetadata: [String] = []
  var channelMetadata: [String] = []
  /// App Context memberships to remove, as (user id, channel id)
  var memberships: [(user: String, channel: String)] = []
  /// Push registrations to remove, as (device token in hex, push type: apns, apns2 or fcm, apns topic)
  var pushDevices: [DocsPushDevice] = []
  var dataSyncUsers: [String] = []
  var dataSyncChannels: [String] = []
  /// DataSync memberships as (id)
  var dataSyncMemberships: [String] = []
  var dataSyncEntities: [String] = []
  var dataSyncRelationships: [String] = []

  mutating func merge(_ other: DocsResourceSet) {
    channels += other.channels
    channelGroups += other.channelGroups
    userMetadata += other.userMetadata
    channelMetadata += other.channelMetadata
    memberships += other.memberships
    pushDevices += other.pushDevices
    dataSyncUsers += other.dataSyncUsers
    dataSyncChannels += other.dataSyncChannels
    dataSyncMemberships += other.dataSyncMemberships
    dataSyncEntities += other.dataSyncEntities
    dataSyncRelationships += other.dataSyncRelationships
  }
}

enum DocsResources {
  /// The resource sets of every area, by role. An area adds itself to `areas` in `DocsResources+<Area>.swift`.
  static func all(for role: DocsRole) -> DocsResourceSet {
    areas.filter { $0.role == role }.reduce(into: DocsResourceSet()) { $0.merge($1.resources) }
  }

  /// One entry per area file. Kept as a literal list so a missing area is a compile-time question, not a runtime one.
  static let areas: [DocsArea] = [
    DocsArea(area: "app-context", role: .open, resources: appContext),
    DocsArea(area: "access-manager", role: .pam, resources: accessManager),
    DocsArea(area: "accessManagerDataSync", role: .datasync, resources: accessManagerDataSync),
    DocsArea(area: "publish", role: .open, resources: publish),
    DocsArea(area: "subscribe", role: .open, resources: subscribe),
    DocsArea(area: "subscribeLegacy", role: .open, resources: subscribeLegacy),
    DocsArea(area: "listenersLegacy", role: .open, resources: listenersLegacy),
    DocsArea(area: "presence", role: .open, resources: presence),
    DocsArea(area: "channelGroups", role: .open, resources: channelGroups),
    DocsArea(area: "entities", role: .open, resources: entities),
    DocsArea(area: "entitiesDataSync", role: .datasync, resources: entitiesDataSync),
    DocsArea(area: "configuration", role: .open, resources: configuration),
    DocsArea(area: "gettingStarted", role: .open, resources: gettingStarted),
    DocsArea(area: "quickstart", role: .open, resources: quickstart),
    DocsArea(area: "misc", role: .open, resources: misc),
    DocsArea(area: "messagePersistence", role: .open, resources: messagePersistence),
    DocsArea(area: "messageActions", role: .open, resources: messageActions),
    DocsArea(area: "fileSharing", role: .open, resources: fileSharing),
    DocsArea(area: "mobilePush", role: .open, resources: mobilePush),
    DocsArea(area: "dataSyncEntities", role: .datasync, resources: dataSyncEntities),
    DocsArea(area: "dataSyncUsers", role: .datasync, resources: dataSyncUsers)
  ]
}

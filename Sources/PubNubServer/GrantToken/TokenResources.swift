//
//  TokenResources.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import PubNubSDK

public extension PubNubServer {
  /// The permissions a Token grants, keyed by resource name or by pattern for each resource type.
  ///
  /// Resource types are channels, channel groups, User IDs, and DataSync entities, relationships and memberships.
  ///
  /// The shape matches the `resources` and `patterns` of a `PAMToken` that `PubNub/parse(token:)` returns, so
  /// what you grant reads back the same way.
  struct TokenResources: Hashable {
    /// The permissions on channels.
    public let channels: [String: PAMPermission]
    /// The permissions on channel groups.
    public let groups: [String: PAMPermission]
    /// The permissions on User IDs.
    public let uuids: [String: PAMPermission]
    /// The permissions on DataSync entities.
    public let dataSyncEntities: [String: PAMPermission]
    /// The permissions on DataSync relationships.
    public let dataSyncRelationships: [String: PAMPermission]
    /// The permissions on DataSync memberships.
    public let dataSyncMemberships: [String: PAMPermission]

    /// Creates the permissions a Token grants.
    ///
    /// - Parameters:
    ///   - channels: The permissions on channels, keyed by channel name or pattern.
    ///   - groups: The permissions on channel groups, keyed by channel group name or pattern.
    ///   - uuids: The permissions on User IDs, keyed by User ID or pattern.
    ///   - dataSyncEntities: The permissions on DataSync entities, keyed by entity ID or pattern.
    ///   - dataSyncRelationships: The permissions on DataSync relationships, keyed by relationship ID or pattern.
    ///   - dataSyncMemberships: The permissions on DataSync memberships, keyed by membership ID or pattern.
    public init(
      channels: [String: PAMPermission] = [:],
      groups: [String: PAMPermission] = [:],
      uuids: [String: PAMPermission] = [:],
      dataSyncEntities: [String: PAMPermission] = [:],
      dataSyncRelationships: [String: PAMPermission] = [:],
      dataSyncMemberships: [String: PAMPermission] = [:]
    ) {
      self.channels = channels
      self.groups = groups
      self.uuids = uuids
      self.dataSyncEntities = dataSyncEntities
      self.dataSyncRelationships = dataSyncRelationships
      self.dataSyncMemberships = dataSyncMemberships
    }
  }
}

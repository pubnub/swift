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
    ///
    /// A channel accepts every `PAMPermission`: `read`, `write`, `manage`, `delete`, `create`, `get`,
    /// `update` and `join`.
    public let channels: [String: PAMPermission]
    /// The permissions on channel groups.
    ///
    /// A channel group accepts only `read` and `manage`.
    public let groups: [String: PAMPermission]
    /// The permissions on User IDs.
    ///
    /// A User ID accepts only `get`, `update` and `delete`.
    public let uuids: [String: PAMPermission]
    /// The permissions on DataSync entities.
    ///
    /// A DataSync entity accepts only `get`, `create`, `update` and `delete`.
    public let dataSyncEntities: [String: PAMPermission]
    /// The permissions on DataSync relationships.
    ///
    /// A DataSync relationship accepts only `get`, `create`, `update` and `delete`.
    public let dataSyncRelationships: [String: PAMPermission]
    /// The permissions on DataSync memberships.
    ///
    /// A DataSync membership accepts only `get`, `create`, `update` and `delete`.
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

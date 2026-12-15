//
//  DataSyncGrant.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import PubNubSDK
import PubNubServerSDK

// MARK: - Grant

/// The permissions a Token issued for the integration and docs snippet suites grants
struct DataSyncGrant: Hashable {
  let resources: PubNubServer.TokenResources
  let patterns: PubNubServer.TokenResources
  /// Patterns on the DataSync built-in `users` resource type, which `PubNubServer.grantToken` doesn't accept
  let userPatterns: [String: PAMPermission]
  /// The projection each `pn-projections` pattern key reads through; `grantToken` meta can't carry it
  let projectionPatterns: [String: String]
  let ttl: Int
  /// The only User ID that may use the Token; any User ID may when `nil`
  let authorizedUserId: String?

  init(
    resources: PubNubServer.TokenResources = PubNubServer.TokenResources(),
    patterns: PubNubServer.TokenResources = PubNubServer.TokenResources(),
    userPatterns: [String: PAMPermission] = [:],
    projectionPatterns: [String: String] = [:],
    ttl: Int = 60,
    authorizedUserId: String? = nil
  ) {
    self.resources = resources
    self.patterns = patterns
    self.userPatterns = userPatterns
    self.projectionPatterns = projectionPatterns
    self.ttl = ttl
    self.authorizedUserId = authorizedUserId
  }

  /// Whether `PubNubServer.grantToken` can issue this grant
  var isGrantTokenInput: Bool {
    userPatterns.isEmpty && projectionPatterns.isEmpty
      && Self.hasOnlyDataSyncCrud(resources) && Self.hasOnlyDataSyncCrud(patterns)
  }

  /// `grantToken` rejects DataSync permissions beyond these, such as `.dataSyncAll`
  private static func hasOnlyDataSyncCrud(_ resources: PubNubServer.TokenResources) -> Bool {
    [resources.dataSyncEntities, resources.dataSyncRelationships, resources.dataSyncMemberships]
      .flatMap(\.values)
      .allSatisfy { $0.isSubset(of: crud) }
  }
}

// MARK: - Suite grants

extension DataSyncGrant {
  private static let testPattern = "^\(Constants.prefix).*"
  private static let projectionChannelPattern = "^__admin__\(Constants.prefix).*"
  private static let crud: PAMPermission = [.get, .create, .update, .delete]

  /// Authorizes the DataSync User, Channel, and Membership integration test suites.
  static let userChannelMembership = DataSyncGrant(
    patterns: PubNubServer.TokenResources(
      channels: [testPattern: crud],
      dataSyncMemberships: [testPattern: crud]
    ),
    userPatterns: [testPattern: crud]
  )

  /// Authorizes the DataSync healthcare Entity and Relationship integration test suites.
  static let healthcareAdmin = DataSyncGrant(
    patterns: PubNubServer.TokenResources(
      dataSyncEntities: [testPattern: crud],
      dataSyncRelationships: [testPattern: crud]
    ),
    projectionPatterns: [
      "datasync:entities:\(testPattern)": "admin",
      "datasync:relationships:\(testPattern)": "admin"
    ]
  )

  /// Authorizes the DataSync healthcare suites under the `__default__` projection.
  static let healthcareDefault = DataSyncGrant(
    patterns: PubNubServer.TokenResources(
      dataSyncEntities: [testPattern: crud],
      dataSyncRelationships: [testPattern: crud]
    )
  )

  /// Authorizes subscribing to the DataSync healthcare Entity and Relationship objects.
  static let healthcareSubscribe = DataSyncGrant(
    patterns: PubNubServer.TokenResources(channels: [projectionChannelPattern: .read])
  )

  /// Authorizes subscribing to the DataSync built-in User, Channel, and Membership objects.
  ///
  /// Built-in objects publish their events on a channel named after the object itself, unlike
  /// custom entities and relationships, which use their `__<projection>__<id>` channel.
  static let userChannelMembershipSubscribe = DataSyncGrant(
    patterns: PubNubServer.TokenResources(channels: [testPattern: .read])
  )
}

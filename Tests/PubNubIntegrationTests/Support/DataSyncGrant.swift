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

// MARK: - Grant

struct DataSyncGrant {
  let patterns: [String: [String: PAMPermission]]
  let resources: [String: [String: PAMPermission]]
  let meta: [String: Any]
  let ttl: Int
  /// The authorized user of the grant, sent as `permissions.uuid`. Omitted from the request body when `nil`.
  let authorizedUserId: String?

  init(
    patterns: [String: [String: PAMPermission]],
    resources: [String: [String: PAMPermission]] = [:],
    meta: [String: Any] = [:],
    ttl: Int = 60,
    authorizedUserId: String? = nil
  ) {
    self.patterns = patterns
    self.resources = resources
    self.meta = meta
    self.ttl = ttl
    self.authorizedUserId = authorizedUserId
  }
}

// MARK: - Suite grants

extension DataSyncGrant {
  private static let testPattern = "^\(Constants.prefix).*"
  private static let projectionChannelPattern = "^__admin__\(Constants.prefix).*"
  private static let crud: PAMPermission = [.get, .create, .update, .delete]

  /// Authorizes the DataSync User, Channel, and Membership integration test suites.
  static let userChannelMembership = DataSyncGrant(
    patterns: [
      "channels": [testPattern: crud],
      "users": [testPattern: crud],
      "datasync:memberships": [testPattern: crud]
    ]
  )

  /// Authorizes the DataSync healthcare Entity and Relationship integration test suites.
  static let healthcareAdmin = DataSyncGrant(
    patterns: [
      "datasync:entities": [testPattern: .dataSyncAll],
      "datasync:relationships": [testPattern: .dataSyncAll]
    ],
    meta: [
      "pn-projections": [
        "pat": [
          "datasync:entities:^\(Constants.prefix).*": "admin",
          "datasync:relationships:^\(Constants.prefix).*": "admin"
        ]
      ]
    ]
  )

  /// Authorizes the DataSync healthcare suites under the `__default__` projection.
  static let healthcareDefault = DataSyncGrant(
    patterns: [
      "datasync:entities": [testPattern: .dataSyncAll],
      "datasync:relationships": [testPattern: .dataSyncAll]
    ]
  )

  /// Authorizes subscribing to the DataSync healthcare Entity and Relationship objects.
  static let healthcareSubscribe = DataSyncGrant(
    patterns: [
      "channels": [projectionChannelPattern: .read]
    ]
  )

  /// Authorizes subscribing to the DataSync built-in User, Channel, and Membership objects.
  ///
  /// Built-in objects publish their events on a channel named after the object itself, unlike
  /// custom entities and relationships, which use their `__<projection>__<id>` channel.
  static let userChannelMembershipSubscribe = DataSyncGrant(
    patterns: [
      "channels": [testPattern: .read]
    ]
  )
}

// MARK: - Request body

extension DataSyncGrant {
  func requestBody() throws -> String {
    var permissions: [String: Any] = [
      "resources": resources.mapValues { $0.mapValues { Int($0.rawValue) } },
      "patterns": patterns.mapValues { $0.mapValues { Int($0.rawValue) } },
      "meta": meta
    ]
    // The authorized user of a v3 grant goes inside `permissions` as `uuid`, as the JavaScript SDK sends it.
    if let authorizedUserId {
      permissions["uuid"] = authorizedUserId
    }
    let payload: [String: Any] = [
      "ttl": ttl,
      "permissions": permissions
    ]

    let data: Data

    do {
      data = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
    } catch {
      throw DataSyncTokenGrantError.invalidRequestBody(error)
    }

    guard let body = String(data: data, encoding: .utf8) else {
      throw DataSyncTokenGrantError.invalidRequestBody(
        DataSyncTokenGrantError.bodyNotUTF8
      )
    }

    return body
  }
}

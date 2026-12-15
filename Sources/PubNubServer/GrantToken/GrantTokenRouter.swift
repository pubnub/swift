//
//  GrantTokenRouter.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import PubNubSDK

/// Builds the Grant Token request: `POST /v3/pam/{subscribeKey}/grant` with a JSON body.
struct GrantTokenRouter: AccessManagerRouter {
  let ttl: Int
  let authorizedUserId: String?
  let resources: PubNubServer.TokenResources
  let patterns: PubNubServer.TokenResources
  let meta: [String: JSONCodableScalar]
  let secretKeyExists: Bool
  let configuration: RouterConfiguration

  init(
    ttl: Int,
    authorizedUserId: String? = nil,
    resources: PubNubServer.TokenResources = PubNubServer.TokenResources(),
    patterns: PubNubServer.TokenResources = PubNubServer.TokenResources(),
    meta: [String: JSONCodableScalar] = [:],
    secretKeyExists: Bool,
    configuration: RouterConfiguration
  ) {
    self.ttl = ttl
    self.authorizedUserId = authorizedUserId
    self.resources = resources
    self.patterns = patterns
    self.meta = meta
    self.secretKeyExists = secretKeyExists
    self.configuration = configuration
  }

  var category: String { "Grant Token" }
  var method: HTTPMethod { .post }

  var path: Result<String, Error> {
    .success(grantPath)
  }

  var queryItems: Result<[URLQueryItem], Error> {
    .success(defaultQueryItems)
  }

  var body: Result<Data?, Error> {
    let requestBody = GrantTokenRequestBody(
      ttl: ttl,
      permissions: .init(
        resources: .init(resources),
        patterns: .init(patterns),
        meta: meta.mapValues { $0.codableValue },
        uuid: authorizedUserId
      )
    )

    do {
      return .success(try Self.encoder.encode(requestBody))
    } catch {
      return .failure(PubNubError(.jsonDataEncodingFailure, router: self, underlying: error))
    }
  }

  var validationError: Error? {
    if let error = keysValidationError {
      return error
    }
    if resources.isEmpty, patterns.isEmpty {
      return PubNubError(.missingRequiredParameter, router: self, additional: [Self.emptyGrantMessage])
    }

    let disallowed = resources.disallowedPermissionMessages(as: .resource)
      + patterns.disallowedPermissionMessages(as: .pattern)
    if !disallowed.isEmpty {
      return PubNubError(.invalidArguments, router: self, additional: disallowed)
    }

    return nil
  }
}

// MARK: - Validation

private extension GrantTokenRouter {
  static let emptyGrantMessage = "Grant Token requires at least one resource or pattern"
}

/// A resource type a Token can grant permissions on, with the permissions Access Manager accepts for it
private enum TokenResourceType: CaseIterable {
  case channel
  case channelGroup
  case userId
  case dataSyncEntity
  case dataSyncRelationship
  case dataSyncMembership

  var allowedPermissions: PAMPermission {
    switch self {
    case .channel:
      return [.read, .write, .manage, .delete, .create, .get, .update, .join]
    case .channelGroup:
      return [.read, .manage]
    case .userId:
      return [.get, .update, .delete]
    case .dataSyncEntity, .dataSyncRelationship, .dataSyncMembership:
      return [.get, .create, .update, .delete]
    }
  }

  var singularName: String {
    switch self {
    case .channel:
      return "Channel"
    case .channelGroup:
      return "Channel group"
    case .userId:
      return "User ID"
    case .dataSyncEntity:
      return "DataSync entity"
    case .dataSyncRelationship:
      return "DataSync relationship"
    case .dataSyncMembership:
      return "DataSync membership"
    }
  }

  var pluralName: String {
    switch self {
    case .channel:
      return "channels"
    case .channelGroup:
      return "channel groups"
    case .userId:
      return "User IDs"
    case .dataSyncEntity:
      return "DataSync entities"
    case .dataSyncRelationship:
      return "DataSync relationships"
    case .dataSyncMembership:
      return "DataSync memberships"
    }
  }
}

/// Whether a grant entry names a resource or a pattern, as validation messages call it
private enum TokenEntryKind: String {
  case resource
  case pattern
}

private extension PubNubServer.TokenResources {
  /// Whether no resource type has any entry
  var isEmpty: Bool {
    TokenResourceType.allCases.allSatisfy { permissions(for: $0).isEmpty }
  }

  func permissions(for type: TokenResourceType) -> [String: PAMPermission] {
    switch type {
    case .channel:
      return channels
    case .channelGroup:
      return groups
    case .userId:
      return uuids
    case .dataSyncEntity:
      return dataSyncEntities
    case .dataSyncRelationship:
      return dataSyncRelationships
    case .dataSyncMembership:
      return dataSyncMemberships
    }
  }

  /// One message per entry holding a permission its resource type doesn't accept, by type and then by name
  func disallowedPermissionMessages(as kind: TokenEntryKind) -> [String] {
    TokenResourceType.allCases.flatMap { type in
      permissions(for: type)
        .sorted { $0.key.utf8.lexicographicallyPrecedes($1.key.utf8) }
        .compactMap { name, permission -> String? in
          let disallowed = permission.subtracting(type.allowedPermissions)
          guard !disallowed.isEmpty else {
            return nil
          }
          return "\(type.singularName) \(kind.rawValue) '\(name)' has permissions not allowed on \(type.pluralName): "
            + "\(disallowed.permissionNames). Allowed: \(type.allowedPermissions.permissionNames)"
        }
    }
  }
}

private extension PAMPermission {
  /// Every single permission Access Manager defines, in bit order
  static let knownPermissions: [PAMPermission] = [.read, .write, .manage, .delete, .create, .get, .update, .join]

  /// The names of the permissions in this set, in bit order, and any bits outside the known permissions
  var permissionNames: String {
    // The description of a single permission is its name
    var names = Self.knownPermissions.filter { contains($0) }.map(\.description)
    let unknown = subtracting(PAMPermission(Self.knownPermissions))
    if !unknown.isEmpty {
      names.append("unknown (raw value \(unknown.rawValue))")
    }
    return names.joined(separator: ", ")
  }
}

// MARK: - Body

private extension GrantTokenRouter {
  // Sorted keys make the body, and so its Signature, deterministic
  static let encoder: JSONEncoder = {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    return encoder
  }()
}

private struct GrantTokenRequestBody: Encodable {
  struct Permissions: Encodable {
    let resources: GrantTokenRequestResources
    let patterns: GrantTokenRequestResources
    let meta: [String: AnyJSON]
    // Encoded only when set
    let uuid: String?
  }

  let ttl: Int
  let permissions: Permissions
}

/// The permissions on each resource type, keyed as the REST API expects
private struct GrantTokenRequestResources: Encodable {
  let channels: [String: UInt32]
  let groups: [String: UInt32]
  let uuids: [String: UInt32]
  let dataSyncEntities: [String: UInt32]
  let dataSyncRelationships: [String: UInt32]
  let dataSyncMemberships: [String: UInt32]

  enum CodingKeys: String, CodingKey {
    case channels
    case groups
    case uuids
    case dataSyncEntities = "datasync:entities"
    case dataSyncRelationships = "datasync:relationships"
    case dataSyncMemberships = "datasync:memberships"
  }

  init(_ resources: PubNubServer.TokenResources) {
    channels = resources.channels.mapValues(\.rawValue)
    groups = resources.groups.mapValues(\.rawValue)
    uuids = resources.uuids.mapValues(\.rawValue)
    dataSyncEntities = resources.dataSyncEntities.mapValues(\.rawValue)
    dataSyncRelationships = resources.dataSyncRelationships.mapValues(\.rawValue)
    dataSyncMemberships = resources.dataSyncMemberships.mapValues(\.rawValue)
  }
}

// MARK: - Response

/// Decodes the Token from a Grant Token response; errors use the Core SDK's default decoding.
struct GrantTokenResponseDecoder: ResponseDecoder {
  typealias Payload = GrantTokenResponsePayload
}

struct GrantTokenResponsePayload: Codable, Hashable {
  struct Content: Codable, Hashable {
    let token: String
  }

  let data: Content
}

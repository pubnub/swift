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
  let signingKeys: SigningKeys
  let configuration: RouterConfiguration

  init(
    ttl: Int,
    authorizedUserId: String? = nil,
    resources: PubNubServer.TokenResources = PubNubServer.TokenResources(),
    patterns: PubNubServer.TokenResources = PubNubServer.TokenResources(),
    meta: [String: JSONCodableScalar] = [:],
    signingKeys: SigningKeys,
    configuration: RouterConfiguration
  ) {
    self.ttl = ttl
    self.authorizedUserId = authorizedUserId
    self.resources = resources
    self.patterns = patterns
    self.meta = meta
    self.signingKeys = signingKeys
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
    // Access Manager judges which permissions each resource type accepts
    return nil
  }
}

// MARK: - Validation

private extension GrantTokenRouter {
  static let emptyGrantMessage = "Grant Token requires at least one resource or pattern"
}

private extension PubNubServer.TokenResources {
  /// Whether no resource type has any entry
  var isEmpty: Bool {
    [channels, groups, uuids, dataSyncEntities, dataSyncRelationships, dataSyncMemberships].allSatisfy(\.isEmpty)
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

//
//  DataSyncTokenGrant.swift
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
import XCTest

// MARK: - Errors

enum DataSyncTokenGrantError: Error {
  case timedOut
}

// MARK: - Token grant

/// Issues the Tokens that authorize the DataSync integration suites, through the Server SDK
enum DataSyncTokenGrant {
  private static let lock = NSLock()
  private static var cachedTokens: [CacheKey: String] = [:]

  /// Returns the Token authorizing `grant`, issuing it on first use.
  static func token(
    credentials: DataSyncTestCredentials,
    grant: DataSyncGrant,
    timeout: TimeInterval = 10.0
  ) throws -> String {
    let cacheKey = CacheKey(subscribeKey: credentials.subscribeKey, grant: grant)

    lock.lock()
    defer { lock.unlock() }

    if let cached = cachedTokens[cacheKey] {
      return cached
    }

    let token = try requestToken(credentials: credentials, grant: grant, timeout: timeout)
    cachedTokens[cacheKey] = token

    return token
  }
}

// MARK: - Request

private extension DataSyncTokenGrant {
  struct CacheKey: Hashable {
    let subscribeKey: String
    let grant: DataSyncGrant
  }

  /// Grants `grant` and blocks until the Token arrives.
  static func requestToken(
    credentials: DataSyncTestCredentials,
    grant: DataSyncGrant,
    timeout: TimeInterval
  ) throws -> String {
    let grantExpect = XCTestExpectation(description: "Grant a DataSync Token")
    let server = PubNubServer(
      configuration: PubNubConfiguration(
        publishKey: credentials.publishKey,
        subscribeKey: credentials.subscribeKey,
        userId: "\(Constants.prefix)token-grant",
        origin: credentials.origin
      ),
      secretKey: credentials.secretKey
    )
    let responseQueue = DispatchQueue(label: "DataSyncTokenGrant")
    var outcome: Result<String, Error>?
    let completion: (Result<String, Error>) -> Void = { result in
      outcome = result
      grantExpect.fulfill()
    }

    if grant.isGrantTokenInput {
      server.grantToken(
        ttl: grant.ttl,
        authorizedUserId: grant.authorizedUserId,
        resources: grant.resources,
        patterns: grant.patterns,
        custom: PubNub.RequestConfiguration(responseQueue: responseQueue),
        completion: completion
      )
    } else {
      // `grantToken` can't express this grant, so send it on the client's session, which the Server SDK signs
      server.pubnub.networkSession.route(
        DataSyncGrantRouter(grant: grant, configuration: server.pubnub.configuration),
        responseDecoder: DataSyncGrantResponseDecoder(),
        responseQueue: responseQueue
      ) { result in
        completion(result.map { $0.payload.data.token })
      }
    }

    guard XCTWaiter.wait(for: [grantExpect], timeout: timeout) == .completed, let outcome = outcome else {
      throw DataSyncTokenGrantError.timedOut
    }

    return try outcome.get()
  }
}

// MARK: - Router

/// The Grant Token request for a DataSync grant that `PubNubServer.grantToken` doesn't accept
private struct DataSyncGrantRouter: HTTPRouter {
  let grant: DataSyncGrant
  let configuration: RouterConfiguration

  var service: PubNubService { .unknown }
  var category: String { "DataSync Grant Token" }
  var method: HTTPMethod { .post }
  var pamVersion: PAMVersionRequirement { .none }
  var validationErrorDetail: String? { nil }

  var path: Result<String, Error> {
    .success("/v3/pam/\(configuration.subscribeKey)/grant")
  }

  var queryItems: Result<[URLQueryItem], Error> {
    .success([])
  }

  var body: Result<Data?, Error> {
    var patterns = permissions(in: grant.patterns)
    patterns["users"] = grant.userPatterns.mapValues(\.rawValue)
    let meta = grant.projectionPatterns.isEmpty ? [:] : ["pn-projections": ["pat": grant.projectionPatterns]]
    let requestBody = DataSyncGrantRequestBody(
      ttl: grant.ttl,
      permissions: .init(
        resources: permissions(in: grant.resources),
        patterns: patterns,
        meta: meta,
        uuid: grant.authorizedUserId
      )
    )

    return Result { try JSONEncoder().encode(requestBody) }
  }

  private func permissions(in resources: PubNubServer.TokenResources) -> [String: [String: UInt32]] {
    [
      "channels": resources.channels.mapValues(\.rawValue),
      "groups": resources.groups.mapValues(\.rawValue),
      "uuids": resources.uuids.mapValues(\.rawValue),
      "datasync:entities": resources.dataSyncEntities.mapValues(\.rawValue),
      "datasync:relationships": resources.dataSyncRelationships.mapValues(\.rawValue),
      "datasync:memberships": resources.dataSyncMemberships.mapValues(\.rawValue)
    ]
  }
}

private struct DataSyncGrantRequestBody: Encodable {
  struct Permissions: Encodable {
    let resources: [String: [String: UInt32]]
    let patterns: [String: [String: UInt32]]
    let meta: [String: [String: [String: String]]]
    // Encoded only when set
    let uuid: String?
  }

  let ttl: Int
  let permissions: Permissions
}

// MARK: - Response

private struct DataSyncGrantResponseDecoder: ResponseDecoder {
  typealias Payload = DataSyncGrantResponse
}

private struct DataSyncGrantResponse: Codable {
  struct Content: Codable {
    let token: String
  }

  let data: Content
}

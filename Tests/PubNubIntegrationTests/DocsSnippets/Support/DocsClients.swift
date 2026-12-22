//
//  DocsClients.swift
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

/// A client a docs test hands to a sample, and the recorder that sees each of its requests.
struct DocsClient {
  let pubnub: PubNub
  let recorder: DocsRequestRecorder
}

extension XCTestCase {
  /// Builds the `pubnub` a sample uses, on the live keyset of `role`, with a request recorder.
  ///
  /// The client is stopped when the test ends: subscriptions left, listeners removed.
  /// On the `pam` and `datasync` roles it carries a short full-access token minted with the secret key.
  func docsClient(
    _ role: DocsRole,
    userId: String = "docs-snippets-user",
    file: StaticString = #filePath,
    line: UInt = #line
  ) throws -> DocsClient {
    let keys = try DocsEnvironment.keys(for: role)
    let configuration = PubNubConfiguration(
      publishKey: keys.publishKey,
      subscribeKey: keys.subscribeKey,
      userId: userId,
      authToken: try DocsTokens.fullAccessToken(for: keys),
      origin: keys.origin,
      durationUntilTimeout: 20
    )
    return makeTrackedClient(configuration: configuration, role: role)
  }

  /// A live twin of a client a sample built itself with `"demo"` keys.
  ///
  /// The sample's own configuration is copied, only the keys (and a token on secured keysets) change.
  /// Call it after `snippet.end`, so the visible text stays exactly as published.
  func docsLiveCopy(of configuration: PubNubConfiguration, role: DocsRole) throws -> DocsClient {
    let keys = try DocsEnvironment.keys(for: role)
    var live = configuration
    live.publishKey = keys.publishKey
    live.subscribeKey = keys.subscribeKey
    live.authToken = try DocsTokens.fullAccessToken(for: keys)
    live.origin = keys.origin
    return makeTrackedClient(configuration: live, role: role)
  }

  /// Builds the `server` a Server SDK sample uses, on the live keyset of `role`. It holds no token, so only the
  /// Signature authorizes its requests. The client is stopped when the test ends.
  func docsServer(_ role: DocsRole, userId: String = "docs-snippets-user") throws -> PubNubServer {
    try docsLiveServer(of: PubNubConfiguration(publishKey: nil, subscribeKey: "", userId: userId), role: role)
  }

  /// A live twin of a server client a sample built itself with `"demo"` keys. See ``docsLiveCopy(of:role:)``.
  func docsLiveServer(of configuration: PubNubConfiguration, role: DocsRole) throws -> PubNubServer {
    let keys = try DocsEnvironment.keys(for: role)
    var live = configuration
    live.publishKey = keys.publishKey
    live.subscribeKey = keys.subscribeKey
    live.origin = keys.origin
    let server = PubNubServer(
      configuration: live,
      secretKey: try XCTUnwrap(keys.secretKey, "docs-snippets: no secret key for the \(role.rawValue) keyset")
    )
    addTeardownBlock {
      server.pubnub.disconnect()
    }
    return server
  }

  private func makeTrackedClient(configuration: PubNubConfiguration, role: DocsRole) -> DocsClient {
    let recorder = DocsRequestRecorder()
    let sessionConfiguration = URLSessionConfiguration.pubnub
    if role == .datasync {
      // Keep HTTP cache validators from adding If-None-Match to DataSync deletes.
      sessionConfiguration.requestCachePolicy = .reloadIgnoringLocalCacheData
      sessionConfiguration.urlCache = nil
    }
    let pubnub = PubNub(
      configuration: configuration,
      session: HTTPSession(configuration: sessionConfiguration, sessionStream: recorder),
      subscribeSession: HTTPSession(configuration: .subscription, sessionStream: recorder),
      // Foreground, not the SDK default background session, so uploads complete inside the test runner.
      fileSession: URLSession(configuration: .default, delegate: FileSessionManager(), delegateQueue: .main)
    )
    // Registered first, so it runs after every cleanup the test registers later (teardown blocks run newest first).
    addTeardownBlock {
      pubnub.removeAllListeners()
      pubnub.removeAllStatusListeners()
      pubnub.unsubscribeAll()
      pubnub.disconnect()
    }
    return DocsClient(pubnub: pubnub, recorder: recorder)
  }
}

/// Mints Access Manager tokens with the secret key of a secured keyset, through the existing integration helper.
///
/// Only a server may hold the secret key, so this happens only in test support, never in a client sample.
enum DocsTokens {
  private static let everything = ".*"

  static let fullAccess = DataSyncGrant(
    patterns: PubNubServer.TokenResources(
      channels: [everything: .dataSyncAll],
      groups: [everything: .all],
      uuids: [everything: .all],
      dataSyncEntities: [everything: .dataSyncAll],
      dataSyncRelationships: [everything: .dataSyncAll],
      dataSyncMemberships: [everything: .dataSyncAll]
    ),
    userPatterns: [everything: .dataSyncAll],
    ttl: 60
  )

  /// A full-access token for a secured role, `nil` on the open keyset.
  static func fullAccessToken(for keys: DocsKeys) throws -> String? {
    guard let secretKey = keys.secretKey else {
      return nil
    }
    return try token(for: keys, secretKey: secretKey, grant: fullAccess)
  }

  static func token(for keys: DocsKeys, secretKey: String, grant: DataSyncGrant) throws -> String {
    try DataSyncTokenGrant.token(
      credentials: DataSyncTestCredentials(
        publishKey: keys.publishKey,
        subscribeKey: keys.subscribeKey,
        secretKey: secretKey,
        origin: keys.origin
      ),
      grant: grant
    )
  }
}

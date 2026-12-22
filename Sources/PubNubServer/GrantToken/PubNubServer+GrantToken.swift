//
//  PubNubServer+GrantToken.swift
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
  /// Issues a Token that grants permissions on channels, channel groups, User IDs, and DataSync entities,
  /// relationships and memberships.
  ///
  /// Hand the Token to the client that needs the access; the client sets it with `PubNub/set(token:)`.
  /// To check what a Token grants, pass it to `PubNub/parse(token:)`, whose `resources` and `patterns`
  /// read back in the same shape as the `resources` and `patterns` you pass here.
  ///
  /// The call fails before sending any request in these cases, and reports the first that applies:
  ///
  /// 1. The configuration has no Publish Key, no Subscribe Key, or neither, and the call fails with
  ///    `PubNubError.Reason.missingPublishKey`, `PubNubError.Reason.missingSubscribeKey` or
  ///    `PubNubError.Reason.missingPublishAndSubscribeKey`. An empty key counts as missing.
  /// 2. The client was created with an empty Secret Key, and the call fails with
  ///    `PubNubError.Reason.missingRequiredParameter`.
  /// 3. The `customConfiguration` of `requestConfig` has a Publish Key that differs from the one the client was
  ///    created with, and the call fails with `PubNubError.Reason.invalidArguments`.
  /// 4. `resources` and `patterns` are both empty, and the call fails with
  ///    `PubNubError.Reason.missingRequiredParameter`.
  ///
  /// Access Manager judges every other input, including the range of `ttl` and the permissions each resource
  /// type accepts, and its rejections fail with the same `PubNubError` reasons as other requests, such as
  /// `PubNubError.Reason.forbidden`.
  ///
  /// A failed request isn't retried automatically, whatever the configuration's `automaticRetry`.
  ///
  /// - Parameters:
  ///   - ttl: The number of minutes the Token stays valid.
  ///   - authorizedUserId: The only User ID that may use the Token. Pass `nil` to let any client use it.
  ///   - resources: The permissions on resources, by name.
  ///   - patterns: The permissions on resources whose names match a regular expression, such as `room-.*`.
  ///   - meta: Scalar values to carry in the Token, such as a role name; `PubNub/parse(token:)` returns them.
  ///   - requestConfig: Overrides for this request, including the queue the completion runs on.
  ///   - completion: The handler that receives the Token, or the error that prevented it from being issued.
  func grantToken(
    ttl: Int,
    authorizedUserId: String? = nil,
    resources: TokenResources = TokenResources(),
    patterns: TokenResources = TokenResources(),
    meta: [String: JSONCodableScalar] = [:],
    custom requestConfig: PubNub.RequestConfiguration = PubNub.RequestConfiguration(),
    completion: @escaping (Result<String, Error>) -> Void
  ) {
    let router = GrantTokenRouter(
      ttl: ttl,
      authorizedUserId: authorizedUserId,
      resources: resources,
      patterns: patterns,
      meta: meta,
      signingKeys: signingKeys,
      configuration: requestConfig.customConfiguration ?? pubnub.configuration
    )

    route(router, responseDecoder: GrantTokenResponseDecoder(), custom: requestConfig) { result in
      completion(result.map(\.data.token))
    }
  }
}

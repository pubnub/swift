//
//  PubNubServer+RevokeToken.swift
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
  /// Invalidates a Token before its TTL expires.
  ///
  /// Use it to cut off a client whose Token is compromised or no longer needed, without waiting for its TTL.
  /// Requests that present a revoked Token fail with `PubNubError.Reason.forbidden`, though a revocation
  /// can take up to a minute to take effect.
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
  /// 4. `token` is empty, and the call fails with `PubNubError.Reason.missingRequiredParameter`.
  ///
  /// Access Manager judges every other Token, and its rejections fail with the same `PubNubError` reasons
  /// as other requests.
  ///
  /// A failed request isn't retried automatically, whatever the configuration's `automaticRetry`.
  ///
  /// - Important: Token revocation is disabled by default. Enable it for the keyset in the Admin Portal.
  ///
  /// - Parameters:
  ///   - token: The Token to invalidate, as issued by
  ///     ``grantToken(ttl:authorizedUserId:resources:patterns:meta:custom:completion:)``.
  ///   - requestConfig: Overrides for this request, including the queue the completion runs on.
  ///   - completion: The handler that runs once Access Manager accepts the revocation, or with the error
  ///     that prevented it.
  func revokeToken(
    _ token: String,
    custom requestConfig: PubNub.RequestConfiguration = PubNub.RequestConfiguration(),
    completion: ((Result<Void, Error>) -> Void)?
  ) {
    let router = RevokeTokenRouter(
      token: token,
      signingKeys: signingKeys,
      configuration: requestConfig.customConfiguration ?? pubnub.configuration
    )

    route(router, responseDecoder: GenericServiceResponseDecoder(), custom: requestConfig) { result in
      completion?(result.map { _ in () })
    }
  }
}

//
//  AccessManagerRouter.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import PubNubSDK

/// A router for an Access Manager request under the keyset's grant path.
///
/// Its requests carry none of the client's own Auth Key or Token, and are never retried automatically.
protocol AccessManagerRouter: AutomaticRetryExemptRouter {
  /// Whether the client was created with a non-empty Secret Key
  var secretKeyExists: Bool { get }
}

extension AccessManagerRouter {
  // Access Manager has no `PubNubService` case, and adding one would change the Core SDK's public API
  var service: PubNubService { .unknown }
  // `.none` keeps the client's own Auth Key or Token out of the request
  var pamVersion: PAMVersionRequirement { .none }
  // The Signature includes the Publish Key, and the path the Subscribe Key
  var keysRequired: PNKeyRequirement { .publishAndSubscribe }

  /// The validation message when the client was created with an empty Secret Key
  static var missingSecretKeyMessage: String { "Missing Secret Key" }

  /// The error for a missing Publish or Subscribe Key, or else for an empty Secret Key, if either applies.
  ///
  /// Each router reports this before the errors of its own inputs.
  var keysValidationError: Error? {
    if let reason = keyValidationErrorReason {
      return PubNubError(reason, router: self)
    }
    if !secretKeyExists {
      return PubNubError(.missingRequiredParameter, router: self, additional: [Self.missingSecretKeyMessage])
    }
    return nil
  }

  /// The path of the Grant Token endpoint, which Revoke Token extends with the Token
  var grantPath: String {
    "/v3/pam/\(configuration.subscribeKey)/grant"
  }
}

extension PubNubServer {
  /// Sends an Access Manager request on the per-call custom session, or else on the client's REST session.
  ///
  /// It attaches no per-request retry operator, and the router is exempt from the session's automatic retry.
  func route<Decoder: ResponseDecoder>(
    _ router: AccessManagerRouter,
    responseDecoder: Decoder,
    custom requestConfig: PubNub.RequestConfiguration,
    completion: @escaping (Result<Decoder.Payload, Error>) -> Void
  ) {
    (requestConfig.customSession ?? pubnub.networkSession).route(
      router,
      requestOperator: nil,
      responseDecoder: responseDecoder,
      responseQueue: requestConfig.responseQueue
    ) { result in
      completion(result.map(\.payload))
    }
  }
}

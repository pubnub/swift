//
//  RevokeTokenRouter.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import PubNubSDK

/// Builds the Revoke Token request: `DELETE /v3/pam/{subscribeKey}/grant/{token}` with no body.
///
/// The Token is percent-encoded in the path with the canonical Access Manager encoding.
struct RevokeTokenRouter: AccessManagerRouter {
  let token: String
  let signingKeys: SigningKeys
  let configuration: RouterConfiguration

  var category: String { "Revoke Token" }
  var method: HTTPMethod { .delete }

  /// The path as sent, with the Token percent-encoded
  var path: Result<String, Error> {
    .success("\(grantPath)/\(token.accessManagerEncoded)")
  }

  var queryItems: Result<[URLQueryItem], Error> {
    .success(defaultQueryItems)
  }

  var validationError: Error? {
    if let error = keysValidationError {
      return error
    }
    if token.isEmpty {
      return PubNubError(.missingRequiredParameter, router: self, additional: [Self.emptyTokenMessage])
    }
    return nil
  }

  // The Core SDK's URL building percent-encodes the path itself, which would encode the `%` of an
  // encoded Token again. It builds the URL up to the grant path, and the encoded Token is appended to that.
  var asURL: Result<URL, Error> {
    if let error = validationError {
      return .failure(error)
    }

    return GrantPathRouter(configuration: configuration, queryItems: queryItems).asURL
      .flatMap { grantURL in
        guard var components = URLComponents(url: grantURL, resolvingAgainstBaseURL: false) else {
          return .failure(URLConvertibleError.urlComponents)
        }
        components.percentEncodedPath += "/\(token.accessManagerEncoded)"
        return components.asURL
      }
  }
}

private extension RevokeTokenRouter {
  static let emptyTokenMessage = "Revoke Token requires a non-empty Token"
}

/// Supplies the Core SDK's scheme, origin and query encoding for ``RevokeTokenRouter/asURL``
private struct GrantPathRouter: AccessManagerRouter {
  let configuration: RouterConfiguration
  let queryItems: Result<[URLQueryItem], Error>

  var category: String { "Revoke Token" }
  var keysRequired: PNKeyRequirement { .none }
  // ``RevokeTokenRouter`` has validated the keys and the Secret Key before it builds its URL with this
  var signingKeys: SigningKeys { SigningKeys(publishKey: configuration.publishKey, secretKeyExists: true) }

  var path: Result<String, Error> {
    .success(grantPath)
  }
}

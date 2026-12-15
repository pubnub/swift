//
//  RequestSigner.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import CryptoKit
import Foundation
import PubNubSDK

/// Adds a `timestamp` and a `v2` Signature to a request, computed with the Secret Key.
///
/// As a `RequestOperator`, it signs each request at the moment it is mutated. Retries rebuild and mutate
/// the request again, so every attempt carries a fresh `timestamp` and Signature. As a `SynchronousRequestSigner`,
/// it signs the file download URLs that `PubNub` builds outside its sessions, at the moment each is built.
struct RequestSigner: RequestOperator, SynchronousRequestSigner {
  /// The Publish Key that the string to sign carries
  let publishKey: String
  /// The Secret Key that keys the HMAC
  let secretKey: String
  /// The clock that supplies the `timestamp` when a request is mutated
  let now: () -> Date

  init(publishKey: String, secretKey: String, now: @escaping () -> Date = Date.init) {
    self.publishKey = publishKey
    self.secretKey = secretKey
    self.now = now
  }

  func mutate(
    _ urlRequest: URLRequest,
    for _: SessionReplaceable,
    completion: @escaping (Result<URLRequest, Error>) -> Void
  ) {
    completion(Result { try signed(urlRequest) })
  }

  /// Returns `request` signed with the current time as its `timestamp`.
  ///
  /// - Parameter request: The request exactly as it will be sent
  /// - Throws: A `PubNubError` with the `.requestMutatorFailure` reason, as ``signed(_:timestamp:)`` does
  func signed(_ request: URLRequest) throws -> URLRequest {
    try signed(request, timestamp: Int(now().timeIntervalSince1970))
  }

  /// Returns `request` with a `timestamp` query item and the `signature` computed over the result.
  ///
  /// Requests for `/time` are returned unchanged, matching the JavaScript SDK.
  ///
  /// - Parameters:
  ///   - request: The request exactly as it will be sent
  ///   - timestamp: Unix time in whole seconds
  /// - Throws: A `PubNubError` with the `.requestMutatorFailure` reason if the request has no valid URL,
  ///   or if its body is signed and isn't valid UTF-8
  func signed(_ request: URLRequest, timestamp: Int) throws -> URLRequest {
    guard let url = request.url, var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
      throw PubNubError(.requestMutatorFailure, additional: ["Unable to sign a request without a valid URL"])
    }

    let path = components.percentEncodedPath
    if path.hasPrefix("/time") {
      return request
    }

    var queryItems = components.percentEncodedQueryItems ?? []
    queryItems.append(URLQueryItem(name: "timestamp", value: String(timestamp)))

    // Publish is signed as GET without a body, whatever its method, matching the JavaScript SDK
    let method = path.hasPrefix("/publish") ? "GET" : request.httpMethod ?? "GET"
    let body = try Self.signedBody(of: request, method: method)
    let stringToSign = [
      method,
      publishKey,
      path,
      Self.canonicalQuery(from: queryItems)
    ].joined(separator: "\n") + "\n" + body

    queryItems.append(URLQueryItem(name: "signature", value: signature(for: stringToSign)))
    components.percentEncodedQueryItems = queryItems

    guard let signedURL = components.url else {
      throw PubNubError(.requestMutatorFailure, additional: ["Unable to build the signed request URL"])
    }

    var signedRequest = request
    signedRequest.url = signedURL
    return signedRequest
  }

  /// The `v2` Signature of `stringToSign`: `v2.` and the URL-safe base64 HMAC-SHA256, without padding.
  func signature(for stringToSign: String) -> String {
    let key = SymmetricKey(data: Data(secretKey.utf8))
    let digest = HMAC<SHA256>.authenticationCode(for: Data(stringToSign.utf8), using: key)
    let base64 = Data(digest).base64EncodedString()
      .replacingOccurrences(of: "+", with: "-")
      .replacingOccurrences(of: "/", with: "_")
      .replacingOccurrences(of: "=", with: "")

    return "v2.\(base64)"
  }
}

// MARK: - Body

private extension RequestSigner {
  /// Methods whose body is part of the string to sign
  static let methodsWithSignedBody: Set<String> = ["POST", "PATCH", "PUT"]

  /// The body as it goes into the string to sign: its UTF-8 text, byte for byte, or empty if it isn't signed.
  ///
  /// - Throws: A `PubNubError` with the `.requestMutatorFailure` reason if a signed body isn't valid UTF-8,
  ///   because the Signature is defined over the body as UTF-8 text
  static func signedBody(of request: URLRequest, method: String) throws -> String {
    guard methodsWithSignedBody.contains(method), let body = request.httpBody else {
      return ""
    }
    guard let text = utf8Text(of: body) else {
      throw PubNubError(.requestMutatorFailure, additional: ["Unable to sign a request body that isn't valid UTF-8"])
    }
    return text
  }

  /// Decodes `data` as UTF-8 without repairing invalid bytes or dropping a byte order mark,
  /// unlike `String(data:encoding:)`, which strips a leading byte order mark.
  static func utf8Text(of data: Data) -> String? {
    var decoder = UTF8()
    var bytes = data.makeIterator()
    var scalars = String.UnicodeScalarView()

    while true {
      switch decoder.decode(&bytes) {
      case let .scalarValue(scalar):
        scalars.append(scalar)
      case .emptyInput:
        return String(scalars)
      case .error:
        return nil
      }
    }
  }
}

// MARK: - Canonical Query

private extension RequestSigner {
  /// Query items decoded, re-encoded canonically, sorted by key in byte order and joined with `&`.
  static func canonicalQuery(from percentEncodedItems: [URLQueryItem]) -> String {
    percentEncodedItems
      .map { item in
        let name = item.name.removingPercentEncoding ?? item.name
        let value = item.value.map { $0.removingPercentEncoding ?? $0 } ?? ""
        return (name: name, value: value.accessManagerEncoded)
      }
      .sorted { lhs, rhs in
        lhs.name == rhs.name
          ? lhs.value.utf8.lexicographicallyPrecedes(rhs.value.utf8)
          : lhs.name.utf8.lexicographicallyPrecedes(rhs.name.utf8)
      }
      .map { "\($0.name)=\($0.value)" }
      .joined(separator: "&")
  }
}

//
//  PubNubServer.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import PubNubSDK

/// A PubNub client that holds a Secret Key and signs its requests.
///
/// Create a `PubNubServer` when you need to work with a keyset that requires Signatures. Use ``pubnub``
/// for every operation; it works exactly like a `PubNub` client, except that every request it sends, including
/// subscribe, heartbeat and leave requests, carries a `timestamp` and a Signature computed with the Secret Key.
/// Requests to the `/time` endpoint aren't signed.
///
/// File downloads are signed too: `download(file:toFileURL:resumeData:downloadTask:completion:)` sends a signed
/// request, and `generateFileDownloadURL(channel:fileId:filename:)` returns a URL that carries a `timestamp` and a
/// Signature. Only the request to PubNub is signed; the storage location it redirects to is already authorized.
/// Unlike a `PubNub` client's, file uploads and downloads don't continue in the background while the app is
/// suspended, because the system could delay a background download until its Signature expires.
///
/// The Signature covers the body of a POST, PATCH or PUT request as UTF-8 text, except for publish requests,
/// which are signed without their body. A request whose signed body isn't valid UTF-8 fails with
/// `PubNubError.Reason.requestMutatorFailure` before it is sent.
///
/// - Important: A request that you send with a custom session, by passing a `PubNub.RequestConfiguration`
///   whose `customSession` is set, bypasses Signing and isn't signed.
/// - Important: Every Signature carries the Publish Key of the configuration you create the client with, and is
///   computed with its Secret Key. A request that you send with a `PubNub.RequestConfiguration` whose
///   `customConfiguration` uses another keyset is still signed with these keys, so the service rejects it.
///   ``grantToken(ttl:authorizedUserId:resources:patterns:meta:custom:completion:)`` and
///   ``revokeToken(_:custom:completion:)`` fail before sending any request when the Publish Key differs.
/// - Note: A file download URL is signed when it's generated, so it stops working once its `timestamp` falls outside
///   the service's Signature window, as a URL from the JavaScript SDK's `getFileUrl` does. Generate a new URL for each
///   download instead of storing one. A download resumed from `resumeData` replays its original signed request with
///   its original `timestamp`, so it can fail for the same reason.
/// - Warning: The Secret Key grants full access to the keyset. Keep it on your servers or in trusted internal
///   tools, and never ship it in an app you distribute to end users.
public struct PubNubServer {
  /// The client that sends signed requests; use it for every PubNub operation.
  public let pubnub: PubNub
  /// The keys every request is signed with, which Access Manager requests check before they are sent
  let signingKeys: SigningKeys

  /// Creates a server client that signs its requests with a Secret Key.
  ///
  /// The client doesn't log the Secret Key at any log level.
  ///
  /// - Parameters:
  ///   - configuration: The configuration of the client. Its Publish Key is part of every Signature.
  ///   - secretKey: The Secret Key of the keyset. If it's empty,
  ///     ``grantToken(ttl:authorizedUserId:resources:patterns:meta:custom:completion:)`` and
  ///     ``revokeToken(_:custom:completion:)`` fail before sending any request. Other requests are still
  ///     sent, signed with the empty key, and a keyset that requires Signatures rejects them.
  ///   - logger: The logger that receives the client's log messages. At the `trace` level they include whole
  ///     requests and responses, and with them the Tokens you grant and revoke, so protect those logs as you
  ///     would the Tokens.
  public init(
    configuration: PubNubConfiguration,
    secretKey: String,
    logger: PubNubLogger = PubNubLogger.defaultLogger()
  ) {
    let signer = RequestSigner(publishKey: configuration.publishKey ?? "", secretKey: secretKey)
    pubnub = PubNub(configuration: configuration, logger: logger, appendingRequestOperator: signer)
    signingKeys = SigningKeys(publishKey: configuration.publishKey, secretKeyExists: !secretKey.isEmpty)
  }
}

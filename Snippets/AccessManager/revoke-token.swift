//
//  revoke-token.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

// snippet.import
import PubNubSDK
import PubNubServerSDK

// snippet.end

// snippet.hide
let server = PubNubServer(
  configuration: PubNubConfiguration(
    publishKey: "demo",
    subscribeKey: "demo",
    userId: "myUniqueUserId"
  ),
  secretKey: "mySecretKey"
)
let token = "p0AkFl043rhDdHRsple3KgQ3NwY6BDcENnctokenVzcqBDczaWdYIGOAeTyWGJI"
// snippet.show

// snippet.revoke-token
// Invalidates a Token that `grantToken` issued, before its TTL expires
server.revokeToken(token) { result in
  switch result {
  case .success:
    print("Token revoked")
  case let .failure(error):
    print("Revoke Token failed: \(error.localizedDescription)")
  }
}
// snippet.end

//
//  server-client.swift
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

// snippet.server-client
// Creates a server client that signs its requests with the Secret Key.
// Keep the Secret Key on your servers; never ship it in an app you distribute to end users.
let server = PubNubServer(
  configuration: PubNubConfiguration(
    publishKey: "demo",
    subscribeKey: "demo",
    userId: "myUniqueUserId"
  ),
  secretKey: "mySecretKey"
)

// Use the wrapped client for every operation; its requests are signed
server.pubnub.publish(channel: "my-channel", message: "Hello from the server") { result in
  switch result {
  case let .success(timetoken):
    print("Message published at: \(timetoken)")
  case let .failure(error):
    print("Publish failed: \(error.localizedDescription)")
  }
}
// snippet.end

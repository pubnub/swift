//
//  DocsResources+MobilePush.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

extension DocsResources {
  /// Literal names of the push samples (`Snippets/Push/push-notifications.swift` on `origin/master`).
  static let mobilePush = DocsResourceSet(
    channels: ["channelSwift", "my_channel", "old_channel"],
    // The fixed test device token (hex of `Data([0x01, 0x02, 0x03, 0x04])`), on legacy push and on APNS2 for `com.app.bundle`.
    pushDevices: [
      DocsPushDevice(token: "01020304", type: "apns", topic: nil, environment: nil),
      DocsPushDevice(token: "01020304", type: "apns2", topic: "com.app.bundle", environment: "production")
    ]
  )
}

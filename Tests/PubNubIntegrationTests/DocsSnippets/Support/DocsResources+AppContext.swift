//
//  DocsResources+AppContext.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

extension DocsResources {
  /// Literal names of the App Context samples (`Snippets/AppContext/app-context.swift` on `origin/master`).
  static let appContext = DocsResourceSet(
    userMetadata: ["some-id", "some-user-id", "someUserId", "my_user", "old_user"],
    channelMetadata: ["some-channel-id", "yourChannelMetadataId", "my_channel", "my_channel_2", "my_channel_id", "old_channel"],
    memberships: [
      (user: "some-user-id", channel: "my_channel"),
      (user: "someUserId", channel: "my_channel"),
      (user: "someUserId", channel: "my_channel_2"),
      (user: "my_user", channel: "my_channel"),
      (user: "my_user", channel: "my_channel_id"),
      (user: "my_user", channel: "old_channel"),
      (user: "old_user", channel: "my_channel")
    ]
  )
}

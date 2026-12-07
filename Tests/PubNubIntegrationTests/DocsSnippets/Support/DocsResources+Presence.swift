//
//  DocsResources+Presence.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

extension DocsResources {
  /// Literal names of the presence samples (`Snippets/Presence/presence.swift`).
  /// The state samples set state for the `myUniqueUserId` user, listed in `userMetadata` only so the lint accepts it
  /// (the janitor clears any metadata of that user, and writes none). `my-unique-uuid` is the user of the where-now sample.
  static let presence = DocsResourceSet(
    channels: ["my-channel", "my_channel", "channelSwift"],
    channelGroups: ["demo", "my-channel-group"],
    userMetadata: ["myUniqueUserId", "my-unique-uuid"]
  )
}

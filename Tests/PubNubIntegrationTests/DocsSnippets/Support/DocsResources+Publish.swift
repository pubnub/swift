//
//  DocsResources+Publish.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

extension DocsResources {
  /// Literal names of the publish samples (`Snippets/Publish/publish.swift` on `origin/master`).
  static let publish = DocsResourceSet(
    channels: ["my-channel", "my_channel"],
    // The `userId` of the pubnub sample, listed so the lint accepts it. The janitor clears any metadata of that user.
    userMetadata: ["myUniqueUserId"]
  )
}

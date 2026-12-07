//
//  DocsResources+SubscribeLegacy.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

extension DocsResources {
  /// Literal names of the legacy subscribe samples (`Snippets/SubscribeOld/subscribe-unsubscribe-old.swift`).
  static let subscribeLegacy = DocsResourceSet(
    channels: ["my_channel", "my_channel-2", "my_channel-3", "a.b.*"],
    channelGroups: ["my_group", "my_group-2", "my_group-3"]
  )
}

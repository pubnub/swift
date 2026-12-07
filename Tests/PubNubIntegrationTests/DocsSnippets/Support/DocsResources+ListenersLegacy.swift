//
//  DocsResources+ListenersLegacy.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

extension DocsResources {
  /// Literal names of the listener and unsubscribe samples (`Snippets/ListenersOld/listeners-old.swift`).
  /// The unsubscribe sample passes `my_channel`, `my_channel-2` and `my_channel-3` as channel groups.
  static let listenersLegacy = DocsResourceSet(
    channels: ["my_channel", "my_channel-2", "my_channel-3"],
    channelGroups: ["my_channel", "my_channel-2", "my_channel-3"]
  )
}

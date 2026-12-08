//
//  DocsResources+Subscribe.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

extension DocsResources {
  /// Literal names of the subscribe samples (`Snippets/SubscribeNew/subscriptions.swift` on `origin/master`).
  static let subscribe = DocsResourceSet(
    channels: ["channel", "channelName", "my_channel", "news-item", "sports-scores", "weather-updates"],
    channelGroups: ["channelGroup", "my_group", "news-feed"],
    channelMetadata: ["channelName"]
  )
}

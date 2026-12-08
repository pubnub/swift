//
//  QuickstartDocsSnippetDeclarations.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

// snippet.quickstart-initialize
import Foundation
import PubNubSDK

// Replace YOUR_PUBLISH_KEY and YOUR_SUBSCRIBE_KEY with your keyset's keys,
// and YOUR_USER_ID with a unique ID for this client
let pubnub = PubNub(configuration: PubNubConfiguration(
    publishKey: "YOUR_PUBLISH_KEY",
    subscribeKey: "YOUR_SUBSCRIBE_KEY",
    userId: "YOUR_USER_ID"
))
// snippet.end
// lint: compile-only the region imports modules, which only compile. QuickstartDocsSnippetTests runs its `pubnub` sample live, in its own region.

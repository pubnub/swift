//
//  DocsResources+Quickstart.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

extension DocsResources {
  /// Literal names of the quickstart samples (`docs/getting-started/quickstart.md`, Swift tab).
  static let quickstart = DocsResourceSet(
    channels: ["quickstart-channel"],
    // The `userId` placeholder of the initialize sample, listed so the lint accepts it. The janitor clears its metadata.
    userMetadata: ["YOUR_USER_ID"]
  )
}

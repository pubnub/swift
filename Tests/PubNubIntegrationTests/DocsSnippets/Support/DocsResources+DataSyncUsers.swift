//
//  DocsResources+DataSyncUsers.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

extension DocsResources {
  /// Literal names of the DataSync user, channel and membership samples (`Snippets/DataSync/data-sync-*.swift`).
  static let dataSyncUsers = DocsResourceSet(
    dataSyncUsers: ["alice", "bob"],
    dataSyncChannels: ["general", "random"],
    dataSyncMemberships: ["general-alice", "general-bob"]
  )
}

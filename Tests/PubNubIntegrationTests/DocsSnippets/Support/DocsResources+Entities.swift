//
//  DocsResources+Entities.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

extension DocsResources {
  /// Literal names of the entity reference samples on the open keyset (`Snippets/Entities/entities.swift`).
  static let entities = DocsResourceSet(
    channels: ["channelName"],
    channelGroups: ["channelGroupName"],
    userMetadata: ["userMetadataId"],
    channelMetadata: ["channelMetadataId"]
  )

  /// Literal names of the Data Sync entity samples, on the DataSync keyset (`Snippets/Entities/entities.swift`).
  static let entitiesDataSync = DocsResourceSet(
    dataSyncUsers: ["player-1"],
    dataSyncChannels: ["team-1"],
    dataSyncEntities: ["match-1"]
  )
}

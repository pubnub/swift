//
//  DocsResources+DataSyncEntities.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

extension DocsResources {
  /// DataSync ids of the entity, relationship and subscription samples (`Snippets/DataSync/data-sync-entities.swift`,
  /// `data-sync-relationships.swift` and `Snippets/SubscribeNew/subscriptions.swift` on `origin/master`).
  ///
  /// `student-alice` is a built-in User entity, the entity A of the enrollment relationship. `course-swift-basics`,
  /// `match-1` and `product-sneaker-42` are `course` entities. Classes are never created or removed by the tests.
  static let dataSyncEntities = DocsResourceSet(
    dataSyncUsers: ["student-alice"],
    dataSyncEntities: ["course-swift-basics", "match-1", "product-sneaker-42"],
    dataSyncRelationships: ["alice-course-swift-basics"]
  )
}

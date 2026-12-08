//
//  DocsResources+AccessManager.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

extension DocsResources {
  /// Literal names of the Access Manager samples (`Snippets/AccessManager/access-manager.swift` on `origin/master`).
  static let accessManager = DocsResourceSet(
    channels: ["access-manager-channel"]
  )

  /// The DataSync entity the parse-token-data-sync sample reads. Its area runs on the datasync keyset.
  static let accessManagerDataSync = DocsResourceSet(
    dataSyncEntities: ["access-manager-entity"]
  )
}

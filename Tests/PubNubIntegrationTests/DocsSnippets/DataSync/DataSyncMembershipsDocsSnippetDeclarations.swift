//
//  DataSyncMembershipsDocsSnippetDeclarations.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

// snippet.import
import PubNubSDK
import Foundation

// snippet.end
// lint: compile-only the sample's import, compiled with the test target

// snippet.membership-payload
// The fields stored on a membership, as a type the SDK can encode into a request and decode from a response
struct MembershipDetails: JSONCodable {
  let role: String
  let unreadCount: Int
  let isMuted: Bool
}

// snippet.end
// lint: used-by test_CreateMembership_MembershipDetails_StoresTheMembership

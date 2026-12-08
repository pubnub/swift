//
//  DataSyncUsersDocsSnippetDeclarations.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

// snippet.import
import PubNubSDK

// snippet.end
// lint: compile-only the sample's import, compiled with the test target

// snippet.user-payload
// The fields stored on a user, as a type the SDK can encode into a request and decode from a response
struct UserProfile: JSONCodable {
  let name: String
  let email: String
  let loginCount: Int
  let isEmailVerified: Bool
}

// snippet.end
// lint: used-by test_CreateUser_UnverifiedStatus_StoresTheProfile

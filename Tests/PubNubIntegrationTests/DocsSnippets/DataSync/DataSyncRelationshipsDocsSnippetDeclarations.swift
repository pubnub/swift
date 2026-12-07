//
//  DataSyncRelationshipsDocsSnippetDeclarations.swift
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

// snippet.relationship-payload
// The fields stored on an `enrollment` relationship, as a type the SDK can encode into a request
// and decode from a response
struct EnrollmentDetails: JSONCodable {
  let role: String
  let completedLessons: Int
  let isActive: Bool
  let grade: String?
}

// snippet.end
// lint: used-by test_CreateRelationship_EnrollmentClass_CreatesRelationship

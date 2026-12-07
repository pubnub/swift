//
//  DataSyncEntitiesDocsSnippetDeclarations.swift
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

// snippet.entity-payload
// The fields stored on a `course` entity, as a type the SDK can encode into a request and decode from a response
struct CourseDetails: JSONCodable {
  let title: String
  let lessonCount: Int
  let isPublished: Bool
  let summary: String?
}

// snippet.end
// lint: used-by test_CreateEntity_CourseClass_CreatesEntity

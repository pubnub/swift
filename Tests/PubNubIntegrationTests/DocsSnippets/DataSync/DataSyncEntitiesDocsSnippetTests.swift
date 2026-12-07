//
//  DataSyncEntitiesDocsSnippetTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import PubNubSDK
import XCTest

/// Live tests for the entity samples in `Snippets/DataSync/data-sync-entities.swift`.
///
/// The `course` class is on the datasync keyset (`tools/datasync-classes.json`). Each test seeds the entities it needs
/// through a second client, so the recording client sees only the sample's own requests. DataSync reads lag: a read
/// that must show a state waits for it, and a one-shot read the sample makes waits until the service answers the same
/// way three times in a row.
final class DataSyncEntitiesDocsSnippetTests: XCTestCase {
  func test_PubNubInit_DemoConfiguration_ReportsConfiguredValues() throws {
    // Act
    // snippet.pubnub
    // Initializes a PubNub object with the configuration
    let pubnub = PubNub(
      configuration: PubNubConfiguration(
        publishKey: "demo",
        subscribeKey: "demo",
        userId: "myUniqueUserId"
      )
    )

    // snippet.end

    // Assert
    XCTAssertEqual(pubnub.configuration.publishKey, "demo")
    XCTAssertEqual(pubnub.configuration.subscribeKey, "demo")
    XCTAssertEqual(pubnub.configuration.userId, "myUniqueUserId")
    let live = try docsLiveCopy(of: pubnub.configuration, role: .datasync)
    let entities = docsSetUp("DataSync: the live copy of the sample's configuration lists course entities") { done in
      live.pubnub.dataSync.getEntities(className: "course", limit: 1) { done($0) }
    }
    XCTAssertNotNil(entities)
    docsAssertRecorded("List DataSync Entities", in: live.recorder)
  }

  func test_GetEntities_CourseClass_PrintsPageOfEntities() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    seedCourse(arranger.pubnub, id: "course-swift-basics", details: swiftBasics(lessonCount: 24, isPublished: false))
    _ = docsSettled(
      "List: course-swift-basics is listed",
      read: { done in
        arranger.pubnub.dataSync.getEntities(className: "course", limit: 20) { result in done(result.map { $0.entities }) }
      },
      accept: { entities in entities.contains { $0.id == "course-swift-basics" } }
    )
    let capture = docsCaptureStdout()

    // Act
    // snippet.get-entities
    // Retrieve a page of entities of your own class
    pubnub.dataSync.getEntities(className: "course", limit: 20) { result in
      switch result {
      case let .success((entities, next)):
        print("The entities: \(entities)")
        print("The next page used for pagination: \(String(describing: next))")
      case let .failure(error):
        print("Get entities request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The next page used for pagination:", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("The entities:"), "get-entities did not print a page. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(
      text.contains("course-swift-basics"),
      "get-entities did not list course-swift-basics. Captured: \(DocsRedact.redact(text))"
    )
    docsAssertRecorded("List DataSync Entities", in: client.recorder)
  }

  func test_GetEntitiesFilterFast_PublishedCourses_PrintsMatchingEntities() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    seedCourse(arranger.pubnub, id: "course-swift-basics", details: swiftBasics(lessonCount: 24, isPublished: true))
    _ = docsSettled(
      "Filter fast: course-swift-basics matches isPublished == true && lessonCount > 20",
      read: { done in
        arranger.pubnub.dataSync.getEntities(
          className: "course",
          limit: 20,
          filterFast: "isPublished == true && lessonCount > 20"
        ) { result in done(result.map { $0.entities }) }
      },
      accept: { entities in entities.contains { $0.id == "course-swift-basics" } }
    )
    let capture = docsCaptureStdout()

    // Act
    // snippet.get-entities-filter-fast
    // Filter strongly consistent data, so a entity you just wrote is matched
    pubnub.dataSync.getEntities(
      className: "course",
      limit: 20,
      filterFast: "isPublished == true && lessonCount > 20"
    ) { result in
      switch result {
      case let .success((entities, _)):
        print("The matching entities: \(entities)")
      case let .failure(error):
        print("Get entities request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The matching entities:", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("course-swift-basics"),
      "get-entities-filter-fast did not list course-swift-basics. Captured: \(DocsRedact.redact(text))"
    )
    docsAssertRecorded("List DataSync Entities", in: client.recorder)
  }

  func test_GetEntitiesFilter_TitleLikeSwift_PrintsMatchingEntities() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    seedCourse(arranger.pubnub, id: "course-swift-basics", details: swiftBasics(lessonCount: 24, isPublished: false))
    _ = docsEventually(
      "Filter: course-swift-basics matches title LIKE \"*Swift*\"",
      read: { done in
        arranger.pubnub.dataSync.getEntities(className: "course", limit: 20, filter: "title LIKE \"*Swift*\"") { result in
          done(result.map { $0.entities })
        }
      },
      accept: { entities in entities.contains { $0.id == "course-swift-basics" } }
    )
    let capture = docsCaptureStdout()

    // Act
    // snippet.get-entities-filter
    // Filter eventually consistent data with the full expression language
    pubnub.dataSync.getEntities(
      className: "course",
      limit: 20,
      filter: "title LIKE \"*Swift*\""
    ) { result in
      switch result {
      case let .success((entities, _)):
        print("The matching entities: \(entities)")
      case let .failure(error):
        print("Get entities request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The matching entities:", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("course-swift-basics"),
      "get-entities-filter did not list course-swift-basics. Captured: \(DocsRedact.redact(text))"
    )
    docsAssertRecorded("List DataSync Entities", in: client.recorder)
  }

  func test_GetEntitiesPagination_CourseClass_PrintsEachPage() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let arranger = try docsClient(.datasync)
    seedCourse(arranger.pubnub, id: "course-swift-basics", details: swiftBasics(lessonCount: 24, isPublished: false))
    _ = docsSettled(
      "List: course-swift-basics is listed for pagination",
      read: { done in
        arranger.pubnub.dataSync.getEntities(className: "course", limit: 20) { result in done(result.map { $0.entities }) }
      },
      accept: { entities in entities.contains { $0.id == "course-swift-basics" } }
    )
    let capture = docsCaptureStdout()

    // Act
    let pubnub = client.pubnub
    // snippet.get-entities-pagination
    // Page through every entity, passing the cursor of each page into the next request
    func fetchEntities(cursor: String? = nil) {
      pubnub.dataSync.getEntities(
        className: "course",
        cursor: cursor,
        limit: 20
      ) { result in
        switch result {
        case let .success((entities, next)):
          print("A page of entities: \(entities)")

          // Stop when the response has no next page
          if let next = next, next.hasNext {
            fetchEntities(cursor: next.cursor)
          }
        case let .failure(error):
          print("Get entities request failed with error: \(error.localizedDescription)")
        }
      }
    }

    fetchEntities()
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "A page of entities:", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("A page of entities:"), "pagination did not print a page. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(
      text.contains("course-swift-basics"),
      "pagination did not list course-swift-basics. Captured: \(DocsRedact.redact(text))"
    )
    docsAssertRecorded("List DataSync Entities", in: client.recorder)
  }

  func test_GetEntity_StoredPayload_PrintsDecodedDetails() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    seedCourse(arranger.pubnub, id: "course-swift-basics", details: swiftBasics(lessonCount: 24, isPublished: false))
    _ = docsSettled(
      "Fetch: course-swift-basics is readable",
      read: { done in arranger.pubnub.dataSync.getEntity(id: "course-swift-basics") { done($0) } },
      accept: { $0.id == "course-swift-basics" }
    )
    let capture = docsCaptureStdout()

    // Act
    // snippet.get-entity
    // Retrieve a single entity by identifier, and decode its payload into your own type
    pubnub.dataSync.getEntity(id: "course-swift-basics") { result in
      switch result {
      case let .success(entity):
        print("The entity for `\(entity.id)`: \(entity)")
        print("It belongs to class `\(entity.className)` at level \(entity.classLevel.stringValue)")
        print("Its eTag, used for optimistic concurrency: \(entity.eTag)")

        do {
          if let details = try entity.payload?.decode(CourseDetails.self) {
            print("\(details.title) has \(details.lessonCount) lessons")
            print("It is published: \(details.isPublished)")
            print("Its summary: \(details.summary ?? "not written yet")")
          } else {
            print("The entity has no stored payload")
          }
        } catch {
          print("Could not decode \(entity.className) version \(entity.classVersion) for entity \(entity.id): \(error)")
        }
      case let .failure(error):
        print("Get entity request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "Its summary:", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("The entity for `course-swift-basics`"),
      "get-entity did not print the entity. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("It belongs to class `course`"),
      "get-entity did not print the class. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("Swift Basics has 24 lessons"),
      "get-entity did not decode the payload. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("It is published: false"),
      "get-entity did not print isPublished. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("Its summary: not written yet"),
      "get-entity did not print the summary. Captured: \(DocsRedact.redact(text))"
    )
    docsAssertRecorded("Fetch DataSync Entity", in: client.recorder)
  }

  func test_CreateEntity_CourseClass_CreatesEntity() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    docsCleanUpAfterTest("DataSync: remove entity course-swift-basics") { done in
      arranger.pubnub.dataSync.removeEntity(id: "course-swift-basics") { done($0.map { _ in () }) }
    }
    let capture = docsCaptureStdout()

    // Act
    // snippet.create-entity
    // Create an entity of your own class
    pubnub.dataSync.createEntity(
      className: "course",
      classVersion: 1,
      id: "course-swift-basics",
      status: "draft",
      payload: CourseDetails(
        title: "Swift Basics",
        lessonCount: 24,
        isPublished: false,
        summary: nil
      )
    ) { result in
      switch result {
      case let .success(entity):
        print("The created entity: \(entity)")
      case let .failure(error):
        print("Create entity request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The created entity:", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("The created entity:"),
      "create-entity did not print the entity. Captured: \(DocsRedact.redact(text))"
    )
    docsAssertRecorded("Create DataSync Entity", in: client.recorder)
    let created = docsEventually(
      "Create: course-swift-basics is readable with the sample's class and status",
      read: { done in arranger.pubnub.dataSync.getEntity(id: "course-swift-basics") { done($0) } },
      accept: { $0.className == "course" && $0.classVersion == 1 && $0.status == "draft" }
    )
    XCTAssertNotNil(created)
  }

  func test_SetEntity_PlaceholderEtag_RejectedAndEntityUnchanged() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    seedCourse(arranger.pubnub, id: "course-swift-basics", details: swiftBasics(lessonCount: 24, isPublished: false))
    _ = docsSettled(
      "Replace: course-swift-basics is readable before the rejected set",
      read: { done in arranger.pubnub.dataSync.getEntity(id: "course-swift-basics") { done($0) } },
      accept: { $0.id == "course-swift-basics" }
    )

    // Act
    // snippet.set-entity
    // Replace every mutable field. Every field to keep must be sent back; an omitted field is cleared
    pubnub.dataSync.setEntity(
      id: "course-swift-basics",
      classVersion: 1,
      status: "published",
      payload: CourseDetails(
        title: "Swift Basics",
        lessonCount: 30,
        isPublished: true,
        summary: "An introduction to Swift for new developers"
      ),
      ifMatchesEtag: "3w5e111uk7djz" // Always provide the eTag from the most recent response
    ) { result in
      switch result {
      case let .success(entity):
        print("The set entity: \(entity)")
      case let .failure(error):
        print("Set entity request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitUntil("Replace DataSync Entity: the sample's request was answered") {
      !client.recorder.records(named: "Replace DataSync Entity").isEmpty
    }
    let replaces = client.recorder.records(named: "Replace DataSync Entity")
    XCTAssertEqual(
      replaces.map(\.succeeded),
      [false],
      "the placeholder eTag must be rejected. Recorded: \(client.recorder.summary)"
    )
    XCTAssertEqual(replaces.first?.statusCode, 412, "the placeholder eTag must fail the precondition")
    let unchanged = docsSettled(
      "Replace: the rejected set left lessonCount at 24",
      read: { done in arranger.pubnub.dataSync.getEntity(id: "course-swift-basics") { done($0) } },
      accept: { storedLessonCount($0) == 24 }
    )
    XCTAssertNotNil(unchanged)
  }

  func test_UpdateEntity_PlaceholderEtag_RejectedAndEntityUnchanged() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    seedCourse(arranger.pubnub, id: "course-swift-basics", details: swiftBasics(lessonCount: 24, isPublished: false))
    _ = docsSettled(
      "Patch: course-swift-basics is readable before the rejected update",
      read: { done in arranger.pubnub.dataSync.getEntity(id: "course-swift-basics") { done($0) } },
      accept: { $0.id == "course-swift-basics" }
    )

    // Act
    // snippet.update-entity
    // Change selected fields, leaving every unaddressed field untouched
    pubnub.dataSync.updateEntity(
      id: "course-swift-basics",
      operations: [
        .replace(path: "/payload/title", value: "Swift Basics (2026)"),
        .replace(path: "/payload/lessonCount", value: 32),
        .replace(path: "/payload/isPublished", value: true),
        .remove(path: "/payload/summary")
      ],
      ifMatchesEtag: "3w5e111uk7djz" // Always provide the eTag from the most recent response
    ) { result in
      switch result {
      case let .success(entity):
        print("The updated entity: \(entity)")
      case let .failure(error):
        print("Update entity request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitUntil("Patch DataSync Entity: the sample's request was answered") {
      !client.recorder.records(named: "Patch DataSync Entity").isEmpty
    }
    let patches = client.recorder.records(named: "Patch DataSync Entity")
    XCTAssertEqual(
      patches.map(\.succeeded),
      [false],
      "the placeholder eTag must be rejected. Recorded: \(client.recorder.summary)"
    )
    XCTAssertEqual(patches.first?.statusCode, 412, "the placeholder eTag must fail the precondition")
    let unchanged = docsSettled(
      "Patch: the rejected update left lessonCount at 24",
      read: { done in arranger.pubnub.dataSync.getEntity(id: "course-swift-basics") { done($0) } },
      accept: { storedLessonCount($0) == 24 }
    )
    XCTAssertNotNil(unchanged)
  }

  func test_UpdateEntityMultipleOperations_PlaceholderEtag_RejectedAndEntityUnchanged() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    seedCourse(arranger.pubnub, id: "course-swift-basics", details: swiftBasics(lessonCount: 24, isPublished: false))
    _ = docsSettled(
      "Patch: course-swift-basics is readable before the rejected atomic patch",
      read: { done in arranger.pubnub.dataSync.getEntity(id: "course-swift-basics") { done($0) } },
      accept: { $0.id == "course-swift-basics" }
    )

    // Act
    // snippet.update-entity-multiple-operations
    // Combine several operations in one atomic patch, and guard the write with the eTag
    pubnub.dataSync.updateEntity(
      id: "course-swift-basics",
      operations: [
        .test(path: "/status", value: "draft"),
        .replace(path: "/payload/lessonCount", value: 30),
        .add(path: "/payload/level", value: "beginner"),
        .copy(from: "/payload/title", path: "/payload/slug"),
        .move(from: "/payload/summary", path: "/payload/description"),
        .remove(path: "/payload/isPublished")
      ],
      ifMatchesEtag: "3w5e111uk7djz" // Always provide the eTag from the most recent response
    ) { result in
      switch result {
      case let .success(entity):
        print("The patched entity: \(entity)")
      case let .failure(error):
        print("Update entity request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitUntil("Patch DataSync Entity: the sample's request was answered") {
      !client.recorder.records(named: "Patch DataSync Entity").isEmpty
    }
    let patches = client.recorder.records(named: "Patch DataSync Entity")
    XCTAssertEqual(
      patches.map(\.succeeded),
      [false],
      "the placeholder eTag must be rejected. Recorded: \(client.recorder.summary)"
    )
    XCTAssertEqual(patches.first?.statusCode, 412, "the placeholder eTag must fail the precondition")
    let unchanged = docsSettled(
      "Patch: the rejected atomic patch left lessonCount at 24",
      read: { done in arranger.pubnub.dataSync.getEntity(id: "course-swift-basics") { done($0) } },
      accept: { storedLessonCount($0) == 24 }
    )
    XCTAssertNotNil(unchanged)
  }

  func test_RemoveEntity_PlaceholderEtag_RejectedAndEntityKept() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    seedCourse(arranger.pubnub, id: "course-swift-basics", details: swiftBasics(lessonCount: 24, isPublished: false))
    _ = docsSettled(
      "Remove: course-swift-basics is readable before the rejected remove",
      read: { done in arranger.pubnub.dataSync.getEntity(id: "course-swift-basics") { done($0) } },
      accept: { $0.id == "course-swift-basics" }
    )

    // Act
    // snippet.remove-entity
    // Remove an entity
    pubnub.dataSync.removeEntity(
      id: "course-swift-basics",
      ifMatchesEtag: "3w5e111uk7djz" // Always provide the eTag from the most recent response
    ) { result in
      switch result {
      case .success:
        print("The entity was removed")
      case let .failure(error):
        print("Remove entity request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitUntil("Remove DataSync Entity: the sample's request was answered") {
      !client.recorder.records(named: "Remove DataSync Entity").isEmpty
    }
    let removes = client.recorder.records(named: "Remove DataSync Entity")
    XCTAssertEqual(
      removes.map(\.succeeded),
      [false],
      "the placeholder eTag must be rejected. Recorded: \(client.recorder.summary)"
    )
    XCTAssertEqual(removes.first?.statusCode, 412, "the placeholder eTag must fail the precondition")
    let kept = docsSettled(
      "Remove: the rejected remove kept course-swift-basics",
      read: { done in arranger.pubnub.dataSync.getEntity(id: "course-swift-basics") { done($0) } },
      accept: { $0.id == "course-swift-basics" }
    )
    XCTAssertNotNil(kept)
  }

  /// The arrange of every entity test: a `course` entity written through `arranger`, removed when the test ends.
  /// The cleanup is registered before the create, so a failed create still cleans up.
  private func seedCourse(_ arranger: PubNub, id: String, details: CourseDetails) {
    docsCleanUpAfterTest("DataSync: remove entity \(id)") { done in
      arranger.dataSync.removeEntity(id: id) { done($0.map { _ in () }) }
    }
    docsSetUp("DataSync: create course \(id)") { done in
      arranger.dataSync.createEntity(
        className: "course",
        classVersion: 1,
        id: id,
        status: "draft",
        payload: details
      ) { done($0) }
    }
  }

  private func swiftBasics(lessonCount: Int, isPublished: Bool) -> CourseDetails {
    CourseDetails(title: "Swift Basics", lessonCount: lessonCount, isPublished: isPublished, summary: nil)
  }
}

/// The `lessonCount` stored in a course entity's payload, or `nil` when the payload does not decode as a course.
private func storedLessonCount(_ entity: PubNubDataSyncEntity) -> Int? {
  try? entity.payload?.decode(CourseDetails.self).lessonCount
}

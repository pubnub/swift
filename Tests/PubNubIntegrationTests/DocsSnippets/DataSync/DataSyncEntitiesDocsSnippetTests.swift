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

// snippet.import
import PubNubSDK

// snippet.end
// lint: compile-only the sample's import, compiled with the test target

import XCTest

/// Live tests for the entity samples of the docs.
///
/// The datasync keyset must define a `course` entity class with the `title`, `lessonCount`, `isPublished` and `summary`
/// fields. Each test seeds the entities it needs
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
    let recorderMark = live.recorder.mark()
    let entities = docsSetUp("DataSync: the live copy of the sample's configuration lists course entities") { done in
      live.pubnub.dataSync.getEntities(className: "course", limit: 1) { done($0) }
    }
    XCTAssertNotNil(entities)
    docsAssertRecorded("List DataSync Entities", in: live.recorder, since: recorderMark)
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
    let recorderMark = client.recorder.mark()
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
    docsAssertRecorded("List DataSync Entities", in: client.recorder, since: recorderMark)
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
    let recorderMark = client.recorder.mark()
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
    docsAssertRecorded("List DataSync Entities", in: client.recorder, since: recorderMark)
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
    let recorderMark = client.recorder.mark()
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
    docsAssertRecorded("List DataSync Entities", in: client.recorder, since: recorderMark)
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
    let recorderMark = client.recorder.mark()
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
    docsAssertRecorded("List DataSync Entities", in: client.recorder, since: recorderMark)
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
    let recorderMark = client.recorder.mark()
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
    docsAssertRecorded("Fetch DataSync Entity", in: client.recorder, since: recorderMark)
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
    let recorderMark = client.recorder.mark()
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
    docsAssertRecorded("Create DataSync Entity", in: client.recorder, since: recorderMark)
    let created = docsEventually(
      "Create: course-swift-basics is readable with the sample's class and status",
      read: { done in arranger.pubnub.dataSync.getEntity(id: "course-swift-basics") { done($0) } },
      accept: { $0.className == "course" && $0.classVersion == 1 && $0.status == "draft" }
    )
    XCTAssertNotNil(created)
  }

  func test_SetEntity_FetchedEtag_StoresPublishedCourse() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedCourse(arranger.pubnub, id: "course-swift-basics", details: swiftBasics(lessonCount: 24, isPublished: false))
    let stale = try XCTUnwrap(readCourse(arranger.pubnub, id: "course-swift-basics")).eTag

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.set-entity
    // Get the entity first, so its eTag matches the latest version
    pubnub.dataSync.getEntity(id: "course-swift-basics") { result in
      switch result {
      case let .success(entity):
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
          ifMatchesEtag: entity.eTag
        ) { result in
          switch result {
          case let .success(updated):
            print("The set entity: \(updated)")
          case let .failure(error):
            print("Set entity request failed with error: \(error.localizedDescription)")
          }
        }
      case let .failure(error):
        print("Get entity request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark, count: 2)
    let stored = docsSettled(
      "DataSync: course-swift-basics holds the published course",
      read: { done in arranger.pubnub.dataSync.getEntity(id: "course-swift-basics") { done($0) } },
      accept: { $0.status == "published" }
    )
    let details = try XCTUnwrap(stored?.payload).decode(CourseDetails.self)
    XCTAssertEqual(details.title, "Swift Basics")
    XCTAssertEqual(details.lessonCount, 30)
    XCTAssertTrue(details.isPublished)
    XCTAssertEqual(details.summary, "An introduction to Swift for new developers")

    // The eTag from before the sample no longer matches the record, so the service refuses the same write
    let baseline = arranger.recorder.records(named: "Data Sync").count
    arranger.pubnub.dataSync.setEntity(
      id: "course-swift-basics",
      classVersion: 1,
      status: "published",
      payload: CourseDetails(title: "Swift Basics", lessonCount: 31, isPublished: true, summary: nil),
      ifMatchesEtag: stale
    ) { _ in }
    docsWaitUntil("DataSync: the stale set was answered") {
      arranger.recorder.records(named: "Data Sync").count > baseline
    }
    XCTAssertEqual(
      arranger.recorder.records(named: "Data Sync").last?.statusCode,
      412,
      "DataSync: the stale eTag was not refused. Recorded: \(arranger.recorder.summary)"
    )
  }

  func test_UpdateEntity_FetchedEtag_PatchesTitleAndDropsSummary() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedCourse(
      arranger.pubnub,
      id: "course-swift-basics",
      details: CourseDetails(
        title: "Swift Basics",
        lessonCount: 24,
        isPublished: false,
        summary: "An introduction to Swift for new developers"
      )
    )
    let stale = try XCTUnwrap(readCourse(arranger.pubnub, id: "course-swift-basics")).eTag

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.update-entity
    // Get the entity first, so its eTag matches the latest version
    pubnub.dataSync.getEntity(id: "course-swift-basics") { result in
      switch result {
      case let .success(entity):
        pubnub.dataSync.updateEntity(
          id: "course-swift-basics",
          operations: [
            .replace(path: "/payload/title", value: "Swift Basics (2026)"),
            .replace(path: "/payload/lessonCount", value: 32),
            .replace(path: "/payload/isPublished", value: true),
            .remove(path: "/payload/summary")
          ],
          ifMatchesEtag: entity.eTag
        ) { result in
          switch result {
          case let .success(updated):
            print("The updated entity: \(updated)")
          case let .failure(error):
            print("Update entity request failed with error: \(error.localizedDescription)")
          }
        }
      case let .failure(error):
        print("Get entity request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark, count: 2)
    let stored = docsSettled(
      "DataSync: course-swift-basics holds the patched course",
      read: { done in arranger.pubnub.dataSync.getEntity(id: "course-swift-basics") { done($0) } },
      accept: { storedLessonCount($0) == 32 }
    )
    let details = try XCTUnwrap(stored?.payload).decode(CourseDetails.self)
    XCTAssertEqual(details.title, "Swift Basics (2026)")
    XCTAssertEqual(details.lessonCount, 32)
    XCTAssertTrue(details.isPublished)
    XCTAssertNil(details.summary)

    // The eTag from before the sample no longer matches the record, so the service refuses the same write
    let baseline = arranger.recorder.records(named: "Data Sync").count
    arranger.pubnub.dataSync.updateEntity(
      id: "course-swift-basics",
      operations: [.replace(path: "/payload/lessonCount", value: 99)],
      ifMatchesEtag: stale
    ) { _ in }
    docsWaitUntil("DataSync: the stale update was answered") {
      arranger.recorder.records(named: "Data Sync").count > baseline
    }
    XCTAssertEqual(
      arranger.recorder.records(named: "Data Sync").last?.statusCode,
      412,
      "DataSync: the stale eTag was not refused. Recorded: \(arranger.recorder.summary)"
    )
  }

  func test_UpdateEntityMultipleOperations_FetchedEtag_PatchesEveryOperation() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedCourse(
      arranger.pubnub,
      id: "course-swift-basics",
      details: CourseDetails(
        title: "Swift Basics",
        lessonCount: 24,
        isPublished: true,
        summary: "An introduction to Swift for new developers"
      )
    )
    let stale = try XCTUnwrap(readCourse(arranger.pubnub, id: "course-swift-basics")).eTag

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.update-entity-multiple-operations
    // Get the entity first, so its eTag matches the latest version
    pubnub.dataSync.getEntity(id: "course-swift-basics") { result in
      switch result {
      case let .success(entity):
        // Combine several operations in one atomic patch, and guard the write with the eTag
        pubnub.dataSync.updateEntity(
          id: "course-swift-basics",
          operations: [
            .test(path: "/status", value: "draft"),
            .replace(path: "/payload/lessonCount", value: 30),
            .add(path: "/payload/level", value: "beginner"),
            .copy(from: "/payload/title", path: "/payload/slug"),
            .copy(from: "/payload/summary", path: "/payload/description"),
            .remove(path: "/payload/summary")
          ],
          ifMatchesEtag: entity.eTag
        ) { result in
          switch result {
          case let .success(updated):
            print("The patched entity: \(updated)")
          case let .failure(error):
            print("Update entity request failed with error: \(error.localizedDescription)")
          }
        }
      case let .failure(error):
        print("Get entity request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark, count: 2)
    let stored = docsSettled(
      "DataSync: course-swift-basics holds every patched field",
      read: { done in arranger.pubnub.dataSync.getEntity(id: "course-swift-basics") { done($0) } },
      accept: { storedLessonCount($0) == 30 }
    )
    XCTAssertEqual(stored?.status, "draft")

    // The patch copies the summary to description and removes the summary, so summary is optional here
    struct PatchedCourse: JSONCodable {
      let title: String
      let slug: String
      let lessonCount: Int
      let isPublished: Bool
      let level: String
      let description: String
      let summary: String?
    }
    let patched = try XCTUnwrap(stored?.payload).decode(PatchedCourse.self)
    XCTAssertEqual(patched.title, "Swift Basics")
    XCTAssertEqual(patched.slug, "Swift Basics")
    XCTAssertEqual(patched.level, "beginner")
    XCTAssertEqual(patched.description, "An introduction to Swift for new developers")
    XCTAssertTrue(patched.isPublished)
    XCTAssertNil(patched.summary)

    // The eTag from before the sample no longer matches the record, so the service refuses the same write
    let baseline = arranger.recorder.records(named: "Data Sync").count
    arranger.pubnub.dataSync.updateEntity(
      id: "course-swift-basics",
      operations: [.replace(path: "/payload/lessonCount", value: 99)],
      ifMatchesEtag: stale
    ) { _ in }
    docsWaitUntil("DataSync: the stale patch was answered") {
      arranger.recorder.records(named: "Data Sync").count > baseline
    }
    XCTAssertEqual(
      arranger.recorder.records(named: "Data Sync").last?.statusCode,
      412,
      "DataSync: the stale eTag was not refused. Recorded: \(arranger.recorder.summary)"
    )
  }

  func test_RemoveEntity_FetchedEtag_RemovesEntity() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedCourse(arranger.pubnub, id: "course-swift-basics", details: swiftBasics(lessonCount: 24, isPublished: false))

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.remove-entity
    // Get the entity first, so its eTag matches the latest version
    pubnub.dataSync.getEntity(id: "course-swift-basics") { result in
      switch result {
      case let .success(entity):
        pubnub.dataSync.removeEntity(
          id: "course-swift-basics",
          ifMatchesEtag: entity.eTag
        ) { result in
          switch result {
          case .success:
            print("The entity was removed")
          case let .failure(error):
            print("Remove entity request failed with error: \(error.localizedDescription)")
          }
        }
      case let .failure(error):
        print("Get entity request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark, count: 2)
    let gone: Bool? = docsEventually(
      "DataSync: course-swift-basics is removed",
      read: { done in
        arranger.pubnub.dataSync.getEntity(id: "course-swift-basics") { result in
          switch result {
          case .success:
            done(.success(false))
          case let .failure(error):
            done(.success(error.pubNubError?.reason == .resourceNotFound))
          }
        }
      },
      accept: { $0 }
    )
    XCTAssertEqual(gone, true, "DataSync: course-swift-basics is still readable after the sample removed it")
  }

  /// The setup of every entity test: a `course` entity written through `arranger`, removed when the test ends.
  /// The cleanup is registered before the create, so a failed create still cleans up.
  private func seedCourse(_ arranger: PubNub, id: String, details: CourseDetails) {
    docsCleanUpAfterTest("DataSync: remove entity \(id)") { done in
      arranger.dataSync.removeEntity(id: id) { done($0.map { _ in () }) }
    }
    docsSetUp("DataSync: create course \(id)", retry: .create(recover: { done in
      arranger.dataSync.getEntity(id: id) { done($0) }
    })) { done in
      arranger.dataSync.createEntity(
        className: "course",
        classVersion: 1,
        id: id,
        status: "draft",
        payload: details
      ) { done($0) }
    }
  }

  /// The readable course `id`, waited for after the seed, so its eTag is the one a sample must send.
  private func readCourse(_ arranger: PubNub, id: String) -> PubNubDataSyncEntity? {
    docsEventually(
      "DataSync: course \(id) is readable",
      read: { done in arranger.dataSync.getEntity(id: id) { done($0) } },
      accept: { $0.id == id }
    )
  }

  private func swiftBasics(lessonCount: Int, isPublished: Bool) -> CourseDetails {
    CourseDetails(title: "Swift Basics", lessonCount: lessonCount, isPublished: isPublished, summary: nil)
  }
}

/// The `lessonCount` stored in a course entity's payload, or `nil` when the payload does not decode as a course.
private func storedLessonCount(_ entity: PubNubDataSyncEntity) -> Int? {
  try? entity.payload?.decode(CourseDetails.self).lessonCount
}

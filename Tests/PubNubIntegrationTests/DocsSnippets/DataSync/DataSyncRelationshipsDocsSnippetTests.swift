//
//  DataSyncRelationshipsDocsSnippetTests.swift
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

/// Live tests for the relationship samples of the docs.
///
/// The datasync keyset must define an `enrollment` relationship class: entity A is `student-alice`, a built-in User
/// entity, and entity B is `course-swift-basics`, a `course` entity. The `enrollment` fields are `role`,
/// `completedLessons`, `isActive` and `grade`. Each test seeds those and the relationship it needs
/// through a second client, so the recording client sees only the sample's own requests. DataSync reads lag: a read
/// that must show a state waits for it, and a one-shot read the sample makes waits until the service answers the same
/// way three times in a row.
final class DataSyncRelationshipsDocsSnippetTests: XCTestCase {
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
    let relationships = docsSetUp("DataSync: the live copy of the sample's configuration lists relationships") { done in
      live.pubnub.dataSync.getRelationships(className: "enrollment", limit: 1) { done($0) }
    }
    XCTAssertNotNil(relationships)
    docsAssertRecorded("List DataSync Relationships", in: live.recorder, since: recorderMark)
  }

  func test_GetRelationships_EnrollmentClass_PrintsPageOfRelationships() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    seedPeople(arranger.pubnub)
    seedEnrollment(arranger.pubnub, id: "alice-course-swift-basics", details: studentDetails(completedLessons: 0))
    _ = docsSettled(
      "List: alice-course-swift-basics is listed",
      read: { done in
        arranger.pubnub.dataSync.getRelationships(className: "enrollment", limit: 20) { result in
          done(result.map { $0.relationships })
        }
      },
      accept: { relationships in relationships.contains { $0.id == "alice-course-swift-basics" } }
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-relationships
    // Retrieve a page of relationships of your own class
    pubnub.dataSync.getRelationships(className: "enrollment", limit: 20) { result in
      switch result {
      case let .success((relationships, next)):
        print("The relationships: \(relationships)")
        print("The next page used for pagination: \(String(describing: next))")
      case let .failure(error):
        print("Get relationships request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The next page used for pagination:", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("The relationships:"),
      "get-relationships did not print a page. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("alice-course-swift-basics"),
      "get-relationships did not list alice-course-swift-basics. Captured: \(DocsRedact.redact(text))"
    )
    docsAssertRecorded("List DataSync Relationships", in: client.recorder, since: recorderMark)
  }

  func test_GetRelationshipsBySide_StudentAlice_PrintsCoursesEnrolled() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    seedPeople(arranger.pubnub)
    seedEnrollment(arranger.pubnub, id: "alice-course-swift-basics", details: studentDetails(completedLessons: 0))
    _ = docsSettled(
      "List by side A: alice-course-swift-basics is listed for student-alice",
      read: { done in
        arranger.pubnub.dataSync.getRelationships(className: "enrollment", entityAId: "student-alice", limit: 20) { result in
          done(result.map { $0.relationships })
        }
      },
      accept: { relationships in relationships.contains { $0.id == "alice-course-swift-basics" } }
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-relationships-by-side
    // Retrieve the relationships whose side A is a specific entity
    pubnub.dataSync.getRelationships(
      className: "enrollment",
      entityAId: "student-alice",
      limit: 20
    ) { result in
      switch result {
      case let .success((relationships, _)):
        print("The courses `student-alice` enrolled in: \(relationships.map { $0.entityBId })")
      case let .failure(error):
        print("Get relationships request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The courses `student-alice` enrolled in:", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("The courses `student-alice` enrolled in: [\"course-swift-basics\"]"),
      "get-relationships-by-side did not print the course. Captured: \(DocsRedact.redact(text))"
    )
    docsAssertRecorded("List DataSync Relationships", in: client.recorder, since: recorderMark)
  }

  func test_GetRelationshipsFilterFast_ActiveEnrollments_PrintsMatchingRelationships() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    seedPeople(arranger.pubnub)
    seedEnrollment(arranger.pubnub, id: "alice-course-swift-basics", details: studentDetails(completedLessons: 12))
    _ = docsSettled(
      "Filter fast: alice-course-swift-basics matches isActive == true && completedLessons >= 10",
      read: { done in
        arranger.pubnub.dataSync.getRelationships(
          className: "enrollment",
          limit: 20,
          filterFast: "isActive == true && completedLessons >= 10"
        ) { result in done(result.map { $0.relationships }) }
      },
      accept: { relationships in relationships.contains { $0.id == "alice-course-swift-basics" } }
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-relationships-filter-fast
    // Filter strongly consistent data, so a relationship you just wrote is matched
    pubnub.dataSync.getRelationships(
      className: "enrollment",
      limit: 20,
      filterFast: "isActive == true && completedLessons >= 10"
    ) { result in
      switch result {
      case let .success((relationships, _)):
        print("The matching relationships: \(relationships)")
      case let .failure(error):
        print("Get relationships request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The matching relationships:", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("alice-course-swift-basics"),
      "get-relationships-filter-fast did not list alice-course-swift-basics. Captured: \(DocsRedact.redact(text))"
    )
    docsAssertRecorded("List DataSync Relationships", in: client.recorder, since: recorderMark)
  }

  func test_GetRelationshipsFilter_RoleLikeStudent_PrintsMatchingRelationships() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    seedPeople(arranger.pubnub)
    seedEnrollment(arranger.pubnub, id: "alice-course-swift-basics", details: studentDetails(completedLessons: 0))
    _ = docsEventually(
      "Filter: alice-course-swift-basics matches role LIKE \"*student*\"",
      read: { done in
        arranger.pubnub.dataSync.getRelationships(
          className: "enrollment",
          limit: 20,
          filter: "role LIKE \"*student*\""
        ) { result in
          done(result.map { $0.relationships })
        }
      },
      accept: { relationships in relationships.contains { $0.id == "alice-course-swift-basics" } }
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-relationships-filter
    // Filter eventually consistent data with the full expression language
    pubnub.dataSync.getRelationships(
      className: "enrollment",
      limit: 20,
      filter: "role LIKE \"*student*\""
    ) { result in
      switch result {
      case let .success((relationships, _)):
        print("The matching relationships: \(relationships)")
      case let .failure(error):
        print("Get relationships request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The matching relationships:", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("alice-course-swift-basics"),
      "get-relationships-filter did not list alice-course-swift-basics. Captured: \(DocsRedact.redact(text))"
    )
    docsAssertRecorded("List DataSync Relationships", in: client.recorder, since: recorderMark)
  }

  func test_GetRelationshipsPagination_EnrollmentClass_PrintsEachPage() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let arranger = try docsClient(.datasync)
    seedPeople(arranger.pubnub)
    seedEnrollment(arranger.pubnub, id: "alice-course-swift-basics", details: studentDetails(completedLessons: 0))
    _ = docsSettled(
      "List: alice-course-swift-basics is listed for pagination",
      read: { done in
        arranger.pubnub.dataSync.getRelationships(className: "enrollment", limit: 20) { result in
          done(result.map { $0.relationships })
        }
      },
      accept: { relationships in relationships.contains { $0.id == "alice-course-swift-basics" } }
    )
    let capture = docsCaptureStdout()

    // Act
    let pubnub = client.pubnub
    let recorderMark = client.recorder.mark()
    // snippet.get-relationships-pagination
    // Page through every relationship, passing the cursor of each page into the next request
    func fetchRelationships(cursor: String? = nil) {
      pubnub.dataSync.getRelationships(
        className: "enrollment",
        cursor: cursor,
        limit: 20
      ) { result in
        switch result {
        case let .success((relationships, next)):
          print("A page of relationships: \(relationships)")

          // Stop when the response has no next page
          if let next = next, next.hasNext {
            fetchRelationships(cursor: next.cursor)
          }
        case let .failure(error):
          print("Get relationships request failed with error: \(error.localizedDescription)")
        }
      }
    }

    fetchRelationships()
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "A page of relationships:", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("A page of relationships:"),
      "pagination did not print a page. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("alice-course-swift-basics"),
      "pagination did not list alice-course-swift-basics. Captured: \(DocsRedact.redact(text))"
    )
    docsAssertRecorded("List DataSync Relationships", in: client.recorder, since: recorderMark)
  }

  func test_GetRelationshipsByEntityB_CourseSwiftBasics_PrintsStudents() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    seedPeople(arranger.pubnub)
    seedEnrollment(arranger.pubnub, id: "alice-course-swift-basics", details: studentDetails(completedLessons: 0))
    _ = docsSettled(
      "List by side B: alice-course-swift-basics is listed for course-swift-basics",
      read: { done in
        arranger.pubnub.dataSync.getRelationships(
          className: "enrollment",
          entityBId: "course-swift-basics",
          limit: 20
        ) { result in
          done(result.map { $0.relationships })
        }
      },
      accept: { relationships in relationships.contains { $0.id == "alice-course-swift-basics" } }
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-relationships-by-entity-b
    // Retrieve the relationships whose side B is a specific entity
    pubnub.dataSync.getRelationships(
      className: "enrollment",
      entityBId: "course-swift-basics",
      limit: 20
    ) { result in
      switch result {
      case let .success((relationships, _)):
        print("The students enrolled in `course-swift-basics`: \(relationships.map { $0.entityAId })")
      case let .failure(error):
        print("Get relationships request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The students enrolled in", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("The students enrolled in `course-swift-basics`: [\"student-alice\"]"),
      "get-relationships-by-entity-b did not print the student. Captured: \(DocsRedact.redact(text))"
    )
    docsAssertRecorded("List DataSync Relationships", in: client.recorder, since: recorderMark)
  }

  func test_GetRelationship_StoredPayload_PrintsDecodedDetails() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    seedPeople(arranger.pubnub)
    seedEnrollment(
      arranger.pubnub,
      id: "alice-course-swift-basics",
      details: EnrollmentDetails(role: "student", completedLessons: 12, isActive: true, grade: "A")
    )
    _ = docsSettled(
      "Fetch: alice-course-swift-basics is readable",
      read: { done in arranger.pubnub.dataSync.getRelationship(id: "alice-course-swift-basics") { done($0) } },
      accept: { $0.id == "alice-course-swift-basics" }
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-relationship
    // Retrieve a single relationship by identifier, and decode its payload into your own type
    pubnub.dataSync.getRelationship(id: "alice-course-swift-basics") { result in
      switch result {
      case let .success(relationship):
        print("The relationship for `\(relationship.id)`: \(relationship)")
        print("It connects `\(relationship.entityAId)` and `\(relationship.entityBId)`")
        print("Its eTag, used for optimistic concurrency: \(relationship.eTag)")

        do {
          if let details = try relationship.payload?.decode(EnrollmentDetails.self) {
            print("The \(details.role) completed \(details.completedLessons) lessons")
            print("The enrollment is active: \(details.isActive)")
            print("Their grade: \(details.grade ?? "not graded yet")")
          } else {
            print("The relationship has no stored payload")
          }
        } catch {
          print(
            "Could not decode \(relationship.className) version \(relationship.classVersion) " +
              "for relationship \(relationship.id): \(error)"
          )
        }
      case let .failure(error):
        print("Get relationship request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "Their grade:", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("The relationship for `alice-course-swift-basics`"),
      "get-relationship did not print the relationship. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("It connects `student-alice` and `course-swift-basics`"),
      "get-relationship did not print the sides. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("The student completed 12 lessons"),
      "get-relationship did not decode the payload. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("The enrollment is active: true"),
      "get-relationship did not print isActive. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("Their grade: A"),
      "get-relationship did not print the grade. Captured: \(DocsRedact.redact(text))"
    )
    docsAssertRecorded("Fetch DataSync Relationship", in: client.recorder, since: recorderMark)
  }

  func test_CreateRelationship_EnrollmentClass_CreatesRelationship() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    seedPeople(arranger.pubnub)
    docsCleanUpAfterTest("DataSync: remove relationship alice-course-swift-basics") { done in
      arranger.pubnub.dataSync.removeRelationship(id: "alice-course-swift-basics") { done($0.map { _ in () }) }
    }
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.create-relationship
    // Connect two entities with a relationship of your own class
    pubnub.dataSync.createRelationship(
      className: "enrollment",
      classVersion: 1,
      entityAId: "student-alice",
      entityBId: "course-swift-basics",
      id: "alice-course-swift-basics",
      status: "active",
      payload: EnrollmentDetails(
        role: "student",
        completedLessons: 0,
        isActive: true,
        grade: nil
      )
    ) { result in
      switch result {
      case let .success(relationship):
        print("The created relationship: \(relationship)")
      case let .failure(error):
        print("Create relationship request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The created relationship:", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("The created relationship:"),
      "create-relationship did not print the relationship. Captured: \(DocsRedact.redact(text))"
    )
    docsAssertRecorded("Create DataSync Relationship", in: client.recorder, since: recorderMark)
    let created = docsEventually(
      "Create: alice-course-swift-basics is readable with the sample's sides and class",
      read: { done in arranger.pubnub.dataSync.getRelationship(id: "alice-course-swift-basics") { done($0) } },
      accept: { $0.entityAId == "student-alice" && $0.entityBId == "course-swift-basics" && $0.className == "enrollment" }
    )
    XCTAssertNotNil(created)
  }

  func test_SetRelationship_FetchedEtag_StoresEnrollmentDetails() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedPeople(arranger.pubnub)
    seedEnrollment(arranger.pubnub, id: "alice-course-swift-basics", details: studentDetails(completedLessons: 8))
    let stale = try XCTUnwrap(readEnrollment(arranger.pubnub, id: "alice-course-swift-basics")).eTag

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.set-relationship
    // Get the relationship first, so its eTag matches the latest version
    pubnub.dataSync.getRelationship(id: "alice-course-swift-basics") { result in
      switch result {
      case let .success(relationship):
        pubnub.dataSync.setRelationship(
          id: "alice-course-swift-basics",
          classVersion: 1,
          status: "active",
          payload: EnrollmentDetails(
            role: "student",
            completedLessons: 12,
            isActive: true,
            grade: "A"
          ),
          ifMatchesEtag: relationship.eTag
        ) { result in
          switch result {
          case let .success(updated):
            print("The set relationship: \(updated)")
          case let .failure(error):
            print("Set relationship request failed with error: \(error.localizedDescription)")
          }
        }
      case let .failure(error):
        print("Get relationship request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark, count: 2)
    let stored = docsSettled(
      "DataSync: alice-course-swift-basics holds 12 completed lessons",
      read: { done in arranger.pubnub.dataSync.getRelationship(id: "alice-course-swift-basics") { done($0) } },
      accept: { storedCompletedLessons($0) == 12 }
    )
    let details = try XCTUnwrap(stored?.payload).decode(EnrollmentDetails.self)
    XCTAssertEqual(details.role, "student")
    XCTAssertTrue(details.isActive)
    XCTAssertEqual(details.grade, "A")

    // The eTag from before the sample no longer matches the record, so the service refuses the same write
    let baseline = arranger.recorder.records(named: "Data Sync").count
    arranger.pubnub.dataSync.setRelationship(
      id: "alice-course-swift-basics",
      classVersion: 1,
      status: "active",
      payload: EnrollmentDetails(role: "student", completedLessons: 12, isActive: true, grade: "A"),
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

  func test_UpdateRelationship_FetchedEtag_PatchesProgressAndRemovesGrade() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedPeople(arranger.pubnub)
    seedEnrollment(
      arranger.pubnub,
      id: "alice-course-swift-basics",
      details: EnrollmentDetails(role: "student", completedLessons: 8, isActive: true, grade: "A")
    )
    let stale = try XCTUnwrap(readEnrollment(arranger.pubnub, id: "alice-course-swift-basics")).eTag

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.update-relationship
    // Get the relationship first, so its eTag matches the latest version
    pubnub.dataSync.getRelationship(id: "alice-course-swift-basics") { result in
      switch result {
      case let .success(relationship):
        pubnub.dataSync.updateRelationship(
          id: "alice-course-swift-basics",
          operations: [
            .replace(path: "/payload/completedLessons", value: 24),
            .replace(path: "/payload/isActive", value: false),
            .remove(path: "/payload/grade")
          ],
          ifMatchesEtag: relationship.eTag
        ) { result in
          switch result {
          case let .success(updated):
            print("The updated relationship: \(updated)")
          case let .failure(error):
            print("Update relationship request failed with error: \(error.localizedDescription)")
          }
        }
      case let .failure(error):
        print("Get relationship request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark, count: 2)
    let stored = docsSettled(
      "DataSync: alice-course-swift-basics holds 24 completed lessons",
      read: { done in arranger.pubnub.dataSync.getRelationship(id: "alice-course-swift-basics") { done($0) } },
      accept: { storedCompletedLessons($0) == 24 }
    )
    let details = try XCTUnwrap(stored?.payload).decode(EnrollmentDetails.self)
    XCTAssertEqual(details.role, "student")
    XCTAssertFalse(details.isActive)
    XCTAssertNil(details.grade)

    // The eTag from before the sample no longer matches the record, so the service refuses the same write
    let baseline = arranger.recorder.records(named: "Data Sync").count
    arranger.pubnub.dataSync.updateRelationship(
      id: "alice-course-swift-basics",
      operations: [.replace(path: "/payload/completedLessons", value: 99)],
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

  func test_RemoveRelationship_FetchedEtag_RemovesRelationship() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedPeople(arranger.pubnub)
    seedEnrollment(arranger.pubnub, id: "alice-course-swift-basics", details: studentDetails(completedLessons: 12))

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.remove-relationship
    // Get the relationship first, so its eTag matches the latest version
    pubnub.dataSync.getRelationship(id: "alice-course-swift-basics") { result in
      switch result {
      case let .success(relationship):
        pubnub.dataSync.removeRelationship(
          id: "alice-course-swift-basics",
          ifMatchesEtag: relationship.eTag
        ) { result in
          switch result {
          case .success:
            print("The relationship was removed")
          case let .failure(error):
            print("Remove relationship request failed with error: \(error.localizedDescription)")
          }
        }
      case let .failure(error):
        print("Get relationship request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark, count: 2)
    let gone: Bool? = docsEventually(
      "DataSync: alice-course-swift-basics is removed",
      read: { done in
        arranger.pubnub.dataSync.getRelationship(id: "alice-course-swift-basics") { result in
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
    XCTAssertEqual(gone, true, "DataSync: alice-course-swift-basics is still readable after the sample removed it")
  }

  /// The setup of every relationship test: the User `student-alice` (entity A) and the `course-swift-basics` entity
  /// (entity B), each removed when the test ends. Registered first, so the relationships a test adds are removed before them.
  private func seedPeople(_ arranger: PubNub) {
    docsCleanUpAfterTest("DataSync: remove user student-alice") { done in
      arranger.dataSync.removeUser(id: "student-alice") { done($0.map { _ in () }) }
    }
    docsSetUp("DataSync: create user student-alice", retry: .create(recover: { done in
      arranger.dataSync.getUser(id: "student-alice") { done($0) }
    })) { done in
      arranger.dataSync.createUser(classVersion: 1, id: "student-alice") { done($0) }
    }
    docsCleanUpAfterTest("DataSync: remove entity course-swift-basics") { done in
      arranger.dataSync.removeEntity(id: "course-swift-basics") { done($0.map { _ in () }) }
    }
    docsSetUp("DataSync: create course course-swift-basics", retry: .create(recover: { done in
      arranger.dataSync.getEntity(id: "course-swift-basics") { done($0) }
    })) { done in
      arranger.dataSync.createEntity(
        className: "course",
        classVersion: 1,
        id: "course-swift-basics",
        status: "draft",
        payload: CourseDetails(title: "Swift Basics", lessonCount: 24, isPublished: false, summary: nil)
      ) { done($0) }
    }
  }

  /// The setup of a relationship: an `enrollment` from `student-alice` to `course-swift-basics`, removed when the test ends.
  /// The cleanup is registered before the create, so a failed create still cleans up.
  private func seedEnrollment(_ arranger: PubNub, id: String, details: EnrollmentDetails) {
    docsCleanUpAfterTest("DataSync: remove relationship \(id)") { done in
      arranger.dataSync.removeRelationship(id: id) { done($0.map { _ in () }) }
    }
    docsSetUp("DataSync: create enrollment \(id)", retry: .create(recover: { done in
      arranger.dataSync.getRelationship(id: id) { done($0) }
    })) { done in
      arranger.dataSync.createRelationship(
        className: "enrollment",
        classVersion: 1,
        entityAId: "student-alice",
        entityBId: "course-swift-basics",
        id: id,
        status: "active",
        payload: details
      ) { done($0) }
    }
  }

  /// The readable enrollment `id`, waited for after the seed, so its eTag is the one a sample must send.
  private func readEnrollment(_ arranger: PubNub, id: String) -> PubNubDataSyncRelationship? {
    docsEventually(
      "DataSync: enrollment \(id) is readable",
      read: { done in arranger.dataSync.getRelationship(id: id) { done($0) } },
      accept: { $0.id == id }
    )
  }

  private func studentDetails(completedLessons: Int) -> EnrollmentDetails {
    EnrollmentDetails(role: "student", completedLessons: completedLessons, isActive: true, grade: nil)
  }
}

/// The `completedLessons` stored in an enrollment's payload, or `nil` when the payload does not decode as an enrollment.
private func storedCompletedLessons(_ relationship: PubNubDataSyncRelationship) -> Int? {
  try? relationship.payload?.decode(EnrollmentDetails.self).completedLessons
}

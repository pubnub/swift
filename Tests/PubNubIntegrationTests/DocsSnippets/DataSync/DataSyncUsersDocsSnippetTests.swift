//
//  DataSyncUsersDocsSnippetTests.swift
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

/// Live tests for the DataSync user samples of the docs.
///
/// Each sample reads or writes users on the DataSync keyset and prints what it got. Each test seeds the
/// records it needs, asserts the request the sample made, and checks the printed result or the stored record.
/// The records a test seeds, and the ones its sample writes, are removed after the test.
final class DataSyncUsersDocsSnippetTests: XCTestCase {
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
    let listed = docsSetUp("DataSync: list with the live copy of the sample's configuration") { done in
      live.pubnub.dataSync.getUsers(limit: 1) { done($0) }
    }
    XCTAssertNotNil(listed)
    docsAssertRecorded("Data Sync", in: live.recorder, since: recorderMark)
  }

  func test_GetUsers_SeededUser_PrintsTheUserList() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(
      pubnub,
      id: "alice",
      payload: UserProfile(name: "Alice Summers", email: "alice@example.com", loginCount: 12, isEmailVerified: true)
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-users
    // Retrieve a page of users
    pubnub.dataSync.getUsers(limit: 20) { result in
      switch result {
      case let .success((users, next)):
        print("The users: \(users)")
        print("The next page used for pagination: \(String(describing: next))")
      case let .failure(error):
        print("Get users request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
    docsWaitForPrint(containing: "The next page used for pagination", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("id: \"alice\""), "DataSync: the user list has no alice. Captured: \(DocsRedact.redact(text))")
  }

  func test_GetUsersFilterFast_VerifiedStatus_PrintsOnlyVerifiedUsers() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(
      arranger.pubnub,
      id: "alice",
      status: "verified",
      payload: UserProfile(name: "Alice Summers", email: "alice@example.com", loginCount: 12, isEmailVerified: true)
    )
    seedUser(
      arranger.pubnub,
      id: "bob",
      status: "unverified",
      payload: UserProfile(name: "Bob Stone", email: "bob@example.com", loginCount: 1, isEmailVerified: false)
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-users-filter-fast
    // Filter strongly consistent data, so a user you just wrote is matched.
    // status is a built-in field that the app sets to "verified" after email verification
    pubnub.dataSync.getUsers(
      limit: 20,
      filterFast: "status == \"verified\""
    ) { result in
      switch result {
      case let .success((users, _)):
        print("The matching users: \(users)")
      case let .failure(error):
        print("Get users request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
    docsWaitForPrint(containing: "The matching users", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("id: \"alice\""),
      "DataSync: the verified user alice is not in the filter result. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertFalse(
      text.contains("id: \"bob\""),
      "DataSync: the unverified user bob matched status == verified. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_GetUsersFilter_NameLikeSummers_PrintsMatchingUsers() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(
      arranger.pubnub,
      id: "alice",
      status: "unverified",
      payload: UserProfile(name: "Alice Summers", email: "alice@example.com", loginCount: 12, isEmailVerified: true)
    )
    seedUser(
      arranger.pubnub,
      id: "bob",
      status: "unverified",
      payload: UserProfile(name: "Bob Stone", email: "bob@example.com", loginCount: 1, isEmailVerified: false)
    )
    let listed = docsSettled(
      "DataSync: alice matches name LIKE *Summers* before the sample reads",
      read: { done in arranger.pubnub.dataSync.getUsers(limit: 20, filter: "name LIKE \"*Summers*\"") { done($0) } },
      accept: { page in page.users.contains { $0.id == "alice" } }
    )
    XCTAssertNotNil(listed)
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-users-filter
    // Filter eventually consistent data with the full expression language.
    // name is the built-in property at /payload/name, and it is fully filterable
    pubnub.dataSync.getUsers(
      limit: 20,
      filter: "name LIKE \"*Summers*\""
    ) { result in
      switch result {
      case let .success((users, _)):
        print("The matching users: \(users)")
      case let .failure(error):
        print("Get users request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
    docsWaitForPrint(containing: "The matching users", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("id: \"alice\""),
      "DataSync: the user alice, whose name matches, is not in the filter result. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertFalse(
      text.contains("id: \"bob\""),
      "DataSync: the user bob, whose name does not match, is in the filter result. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_GetUsersPagination_SeededUsers_PrintsEveryUser() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(
      pubnub,
      id: "alice",
      payload: UserProfile(name: "Alice Summers", email: "alice@example.com", loginCount: 12, isEmailVerified: true)
    )
    seedUser(
      pubnub,
      id: "bob",
      payload: UserProfile(name: "Bob Stone", email: "bob@example.com", loginCount: 1, isEmailVerified: false)
    )
    let listed = docsSettled(
      "DataSync: alice and bob are listed",
      read: { done in pubnub.dataSync.getUsers(limit: 20) { done($0) } },
      accept: { page in Set(page.users.map(\.id)).isSuperset(of: ["alice", "bob"]) }
    )
    XCTAssertNotNil(listed)
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-users-pagination
    // Page through every user, passing the cursor of each page into the next request
    func fetchUsers(cursor: String? = nil) {
      pubnub.dataSync.getUsers(
        cursor: cursor,
        limit: 20
      ) { result in
        switch result {
        case let .success((users, next)):
          print("A page of users: \(users)")

          // Stop when the response has no next page
          if let next = next, next.hasNext {
            fetchUsers(cursor: next.cursor)
          }
        case let .failure(error):
          print("Get users request failed with error: \(error.localizedDescription)")
        }
      }
    }

    fetchUsers()
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
    docsWaitForPrint(containing: "A page of users", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("id: \"alice\""),
      "DataSync: alice is not on a printed page. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(text.contains("id: \"bob\""), "DataSync: bob is not on a printed page. Captured: \(DocsRedact.redact(text))")
  }

  func test_CreateUser_UnverifiedStatus_StoresTheProfile() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("DataSync: remove user alice") { done in
      pubnub.dataSync.removeUser(id: "alice") { done($0) }
    }
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.create-user
    // Create a user whose email is not verified yet
    pubnub.dataSync.createUser(
      classVersion: 1,
      id: "alice",
      status: "unverified",
      payload: UserProfile(
        name: "Alice Summers",
        email: "alice@example.com",
        loginCount: 0,
        isEmailVerified: false
      )
    ) { result in
      switch result {
      case let .success(user):
        print("The created user: \(user)")
      case let .failure(error):
        print("Create user request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
    docsWaitForPrint(containing: "The created user", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("id: \"alice\""),
      "DataSync: the created user is not printed. Captured: \(DocsRedact.redact(text))"
    )
    let stored = docsEventually(
      "DataSync: alice holds the unverified profile",
      read: { done in pubnub.dataSync.getUser(id: "alice") { done($0) } },
      accept: { $0.id == "alice" && $0.status == "unverified" }
    )
    let profile = try XCTUnwrap(stored?.payload).decode(UserProfile.self)
    XCTAssertEqual(profile.name, "Alice Summers")
    XCTAssertEqual(profile.loginCount, 0)
    XCTAssertFalse(profile.isEmailVerified)
  }

  func test_GetUser_RenamedNameField_PrintsTheDecodedName() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(
      arranger.pubnub,
      id: "alice",
      status: "unverified",
      payload: UserProfile(name: "Alice Summers", email: "alice@example.com", loginCount: 12, isEmailVerified: true)
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-user
    // Retrieve a single user by identifier, and decode its payload into your own type
    pubnub.dataSync.getUser(id: "alice") { result in
      switch result {
      case let .success(user):
        print("The user for `\(user.id)`: \(user)")
        print("Its eTag, used for optimistic concurrency: \(user.eTag)")

        do {
          if let profile = try user.payload?.decode(UserProfile.self) {
            print("\(profile.name) has logged in \(profile.loginCount) times")
            print("Their email is verified: \(profile.isEmailVerified)")
          } else {
            print("The user has no stored payload")
          }
        } catch {
          print("Could not decode \(user.className) version \(user.classVersion) for user \(user.id): \(error)")
        }
      case let .failure(error):
        print("Get user request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
    docsWaitForPrint(containing: "Their email is verified", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("Alice Summers has logged in 12 times"),
      "DataSync: the name was not decoded from the renamed field. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("Their email is verified: true"),
      "DataSync: the verified flag was not decoded. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertFalse(
      text.contains("Could not decode"),
      "DataSync: the stored profile did not decode. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_SetUser_FetchedEtag_StoresVerifiedProfile() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let seeded = try XCTUnwrap(
      seedUser(
        arranger.pubnub,
        id: "alice",
        status: "unverified",
        payload: UserProfile(name: "Alice Summers", email: "alice@example.com", loginCount: 0, isEmailVerified: false)
      )
    )
    let stale = seeded.eTag

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.set-user
    // Get the user first, so its eTag matches the latest version
    pubnub.dataSync.getUser(id: "alice") { result in
      switch result {
      case let .success(user):
        // Verified users carry status "verified", which get-users-filter-fast matches
        pubnub.dataSync.setUser(
          id: "alice",
          classVersion: 1,
          status: "verified",
          payload: UserProfile(
            name: "Alice R. Summers",
            email: "alice.summers@example.com",
            loginCount: 12,
            isEmailVerified: true
          ),
          ifMatchesEtag: user.eTag
        ) { result in
          switch result {
          case let .success(updated):
            print("The set user: \(updated)")
          case let .failure(error):
            print("Set user request failed with error: \(error.localizedDescription)")
          }
        }
      case let .failure(error):
        print("Get user request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark, count: 2)
    let stored = docsSettled(
      "DataSync: alice holds the verified profile",
      read: { done in arranger.pubnub.dataSync.getUser(id: "alice") { done($0) } },
      accept: { $0.status == "verified" }
    )
    let profile = try XCTUnwrap(stored?.payload).decode(UserProfile.self)
    XCTAssertEqual(profile.name, "Alice R. Summers")
    XCTAssertEqual(profile.email, "alice.summers@example.com")
    XCTAssertEqual(profile.loginCount, 12)
    XCTAssertTrue(profile.isEmailVerified)

    // The eTag from before the sample no longer matches the record, so the service refuses the same write
    let baseline = arranger.recorder.records(named: "Data Sync").count
    arranger.pubnub.dataSync.setUser(
      id: "alice",
      classVersion: 1,
      status: "verified",
      payload: UserProfile(name: "Alice R. Summers", email: "alice.summers@example.com", loginCount: 12, isEmailVerified: true),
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

  func test_UpdateUser_FetchedEtag_PatchesStatusAndPayload() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let seeded = try XCTUnwrap(
      seedUser(
        arranger.pubnub,
        id: "alice",
        status: "unverified",
        payload: UserProfile(name: "Alice Summers", email: "alice@example.com", loginCount: 12, isEmailVerified: false)
      )
    )
    let stale = seeded.eTag

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.update-user
    // Get the user first, so its eTag matches the latest version
    pubnub.dataSync.getUser(id: "alice") { result in
      switch result {
      case let .success(user):
        pubnub.dataSync.updateUser(
          id: "alice",
          operations: [
            .replace(path: "/status", value: "verified"),
            .replace(path: "/payload/email", value: "alice.summers@example.com"),
            .replace(path: "/payload/isEmailVerified", value: true),
            .replace(path: "/payload/loginCount", value: 13),
            .add(path: "/payload/nickname", value: "Ali")
          ],
          ifMatchesEtag: user.eTag
        ) { result in
          switch result {
          case let .success(updated):
            print("The updated user: \(updated)")
          case let .failure(error):
            print("Update user request failed with error: \(error.localizedDescription)")
          }
        }
      case let .failure(error):
        print("Get user request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark, count: 2)
    let stored = docsSettled(
      "DataSync: alice holds the patched status and profile",
      read: { done in arranger.pubnub.dataSync.getUser(id: "alice") { done($0) } },
      accept: { $0.status == "verified" }
    )
    let profile = try XCTUnwrap(stored?.payload).decode(UserProfile.self)
    XCTAssertEqual(profile.name, "Alice Summers")
    XCTAssertEqual(profile.email, "alice.summers@example.com")
    XCTAssertEqual(profile.loginCount, 13)
    XCTAssertTrue(profile.isEmailVerified)

    // The eTag from before the sample no longer matches the record, so the service refuses the same write
    let baseline = arranger.recorder.records(named: "Data Sync").count
    arranger.pubnub.dataSync.updateUser(
      id: "alice",
      operations: [.replace(path: "/payload/loginCount", value: 99)],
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

  func test_RemoveUser_FetchedEtag_RemovesUser() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(
      arranger.pubnub,
      id: "alice",
      status: "verified",
      payload: UserProfile(name: "Alice Summers", email: "alice@example.com", loginCount: 12, isEmailVerified: true)
    )

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.remove-user
    // Get the user first, so its eTag matches the latest version
    pubnub.dataSync.getUser(id: "alice") { result in
      switch result {
      case let .success(user):
        pubnub.dataSync.removeUser(
          id: "alice",
          ifMatchesEtag: user.eTag
        ) { result in
          switch result {
          case .success:
            print("The user was removed")
          case let .failure(error):
            print("Remove user request failed with error: \(error.localizedDescription)")
          }
        }
      case let .failure(error):
        print("Get user request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark, count: 2)
    let gone: Bool? = docsEventually(
      "DataSync: alice is removed",
      read: { done in
        arranger.pubnub.dataSync.getUser(id: "alice") { result in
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
    XCTAssertEqual(gone, true, "DataSync: alice is still readable after the sample removed it")
  }

  /// Creates a user, removes it after the test, and waits until a read returns it.
  @discardableResult
  private func seedUser(
    _ pubnub: PubNub,
    id: String,
    status: String = "active",
    payload: JSONCodable? = nil
  ) -> PubNubDataSyncUser? {
    docsCleanUpAfterTest("DataSync: remove user \(id)") { done in
      pubnub.dataSync.removeUser(id: id) { done($0) }
    }
    docsSetUp("DataSync: create user \(id)", retry: .create(recover: { done in
      pubnub.dataSync.getUser(id: id) { done($0) }
    })) { done in
      pubnub.dataSync.createUser(classVersion: 1, id: id, status: status, payload: payload) { done($0) }
    }
    return docsEventually(
      "DataSync: user \(id) is readable",
      read: { done in pubnub.dataSync.getUser(id: id) { done($0) } },
      accept: { $0.id == id }
    )
  }
}

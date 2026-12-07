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
import PubNubSDK
import XCTest

/// Live tests for the DataSync user samples in `Snippets/DataSync/data-sync-users.swift`.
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
    let listed = docsSetUp("DataSync: list with the live copy of the sample's configuration") { done in
      live.pubnub.dataSync.getUsers(limit: 1) { done($0) }
    }
    XCTAssertNotNil(listed)
    docsAssertRecorded("Data Sync", in: live.recorder)
  }

  func test_GetUsers_SeededUser_PrintsTheUserList() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(
      pubnub,
      id: "alice",
      payload: UserProfile(fullName: "Alice Summers", email: "alice@example.com", loginCount: 12, isEmailVerified: true)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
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
    docsAssertRecorded("Data Sync", in: client.recorder, count: baseline + 1)
    docsWaitForPrint(containing: "The next page used for pagination", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("id: \"alice\""), "DataSync: the user list has no alice. Captured: \(DocsRedact.redact(text))")
  }

  func test_GetUsersFilterFast_SeededUsers_ReportsUnknownPayloadField() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(
      pubnub,
      id: "alice",
      payload: UserProfile(fullName: "Alice Summers", email: "alice@example.com", loginCount: 12, isEmailVerified: true)
    )
    seedUser(
      pubnub,
      id: "bob",
      payload: UserProfile(fullName: "Bob Stone", email: "bob@example.com", loginCount: 1, isEmailVerified: false)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.get-users-filter-fast
    // Filter strongly consistent data, so a user you just wrote is matched
    pubnub.dataSync.getUsers(
      limit: 20,
      filterFast: "isEmailVerified == true && loginCount > 5"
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
    docsWaitUntil("the sample's request completed") {
      client.recorder.records(named: "Data Sync").count >= baseline + 1
    }
    docsWaitForPrint(containing: "Get users request failed with error", in: capture)
    let text = capture.stop()

    // The built-in class indexes no payload field, so the service rejects the filter and names the first unknown field.
    let request = client.recorder.records(named: "Data Sync").last
    XCTAssertEqual(request?.succeeded, false,
      "DataSync: the filter on isEmailVerified was not rejected. Recorded: \(client.recorder.summary)")
    XCTAssertTrue(
      text.contains("Unknown field: isEmailVerified."),
      "DataSync: the sample did not print the unknown field isEmailVerified. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("Known filterable fields"),
      "DataSync: the sample did not print the filterable fields. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_GetUsersFilter_SeededUsers_ReportsUnknownPayloadField() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(
      pubnub,
      id: "alice",
      payload: UserProfile(fullName: "Alice Summers", email: "alice@example.com", loginCount: 12, isEmailVerified: true)
    )
    seedUser(
      pubnub,
      id: "bob",
      payload: UserProfile(fullName: "Bob Stone", email: "bob@example.com", loginCount: 1, isEmailVerified: false)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.get-users-filter
    // Filter eventually consistent data with the full expression language
    pubnub.dataSync.getUsers(
      limit: 20,
      filter: "fullName LIKE \"*Summers*\""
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
    docsWaitUntil("the sample's request completed") {
      client.recorder.records(named: "Data Sync").count >= baseline + 1
    }
    docsWaitForPrint(containing: "Get users request failed with error", in: capture)
    let text = capture.stop()

    // The built-in class indexes no payload field, so the service rejects the filter and names the first unknown field.
    let request = client.recorder.records(named: "Data Sync").last
    XCTAssertEqual(request?.succeeded, false,
      "DataSync: the filter on fullName was not rejected. Recorded: \(client.recorder.summary)")
    XCTAssertTrue(
      text.contains("Unknown field: fullName."),
      "DataSync: the sample did not print the unknown field fullName. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("Known filterable fields"),
      "DataSync: the sample did not print the filterable fields. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_GetUsersPagination_SeededUsers_PrintsEveryUser() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(
      pubnub,
      id: "alice",
      payload: UserProfile(fullName: "Alice Summers", email: "alice@example.com", loginCount: 12, isEmailVerified: true)
    )
    seedUser(
      pubnub,
      id: "bob",
      payload: UserProfile(fullName: "Bob Stone", email: "bob@example.com", loginCount: 1, isEmailVerified: false)
    )
    let listed = docsSettled(
      "DataSync: alice and bob are listed",
      read: { done in pubnub.dataSync.getUsers(limit: 20) { done($0) } },
      accept: { page in Set(page.users.map(\.id)).isSuperset(of: ["alice", "bob"]) }
    )
    XCTAssertNotNil(listed)
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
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
    docsAssertRecorded("Data Sync", in: client.recorder, count: baseline + 1)
    docsWaitForPrint(containing: "A page of users", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("id: \"alice\""),
      "DataSync: alice is not on a printed page. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(text.contains("id: \"bob\""), "DataSync: bob is not on a printed page. Captured: \(DocsRedact.redact(text))")
  }

  func test_CreateUser_UserProfile_StoresTheProfile() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("DataSync: remove user alice") { done in
      pubnub.dataSync.removeUser(id: "alice") { done($0) }
    }
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.create-user
    // Create a user
    pubnub.dataSync.createUser(
      classVersion: 1,
      id: "alice",
      status: "active",
      payload: UserProfile(
        fullName: "Alice Summers",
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
    docsAssertRecorded("Data Sync", in: client.recorder, count: baseline + 1)
    docsWaitForPrint(containing: "The created user", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("id: \"alice\""),
      "DataSync: the created user is not printed. Captured: \(DocsRedact.redact(text))")
    let stored = docsEventually(
      "DataSync: alice holds the created profile",
      read: { done in pubnub.dataSync.getUser(id: "alice") { done($0) } },
      accept: { $0.id == "alice" }
    )
    let profile = try XCTUnwrap(stored?.payload).decode(UserProfile.self)
    XCTAssertEqual(profile.fullName, "Alice Summers")
    XCTAssertEqual(profile.loginCount, 0)
    XCTAssertFalse(profile.isEmailVerified)
  }

  func test_GetUser_SeededProfile_PrintsTheDecodedProfile() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(
      pubnub,
      id: "alice",
      payload: UserProfile(fullName: "Alice Summers", email: "alice@example.com", loginCount: 12, isEmailVerified: true)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.get-user
    // Retrieve a single user by identifier, and decode its payload into your own type
    pubnub.dataSync.getUser(id: "alice") { result in
      switch result {
      case let .success(user):
        print("The user for `\(user.id)`: \(user)")
        print("Its eTag, used for optimistic concurrency: \(user.eTag)")

        do {
          if let profile = try user.payload?.decode(UserProfile.self) {
            print("\(profile.fullName) has logged in \(profile.loginCount) times")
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
    docsAssertRecorded("Data Sync", in: client.recorder, count: baseline + 1)
    docsWaitForPrint(containing: "Their email is verified", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("Alice Summers has logged in 12 times"),
      "DataSync: the profile was not decoded. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(text.contains("Their email is verified: true"),
      "DataSync: the verified flag was not decoded. Captured: \(DocsRedact.redact(text))")
  }

  func test_SetUser_PlaceholderEtag_RejectedAndUnchanged() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(
      pubnub,
      id: "alice",
      payload: UserProfile(fullName: "Alice Summers", email: "alice@example.com", loginCount: 0, isEmailVerified: false)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.set-user
    // Replace every mutable field. Every field to keep must be sent back; an omitted field is cleared
    pubnub.dataSync.setUser(
      id: "alice",
      classVersion: 1,
      status: "active",
      payload: UserProfile(
        fullName: "Alice R. Summers",
        email: "alice.summers@example.com",
        loginCount: 12,
        isEmailVerified: true
      ),
      ifMatchesEtag: "3w5e111uk7djz" // Always provide the eTag from the most recent response
    ) { result in
      switch result {
      case let .success(user):
        print("The set user: \(user)")
      case let .failure(error):
        print("Set user request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitUntil("the sample's request completed") {
      client.recorder.records(named: "Data Sync").count >= baseline + 1
    }
    docsWaitForPrint("the sample's result", in: capture) { $0.contains("Set user request failed") }
    let text = capture.stop()

    // The placeholder eTag does not match the stored record, so the service answers 412 and keeps the record unchanged.
    let request = client.recorder.records(named: "Data Sync").last
    XCTAssertEqual(request?.statusCode, 412,
      "DataSync: the set did not reach the service as a 412. Recorded: \(client.recorder.summary)")
    XCTAssertTrue(text.contains("If-Match precondition failed"),
      "DataSync: unexpected answer. Captured: \(DocsRedact.redact(text))")
    let stored = docsSettled(
      "DataSync: alice is unchanged after the rejected set",
      read: { done in pubnub.dataSync.getUser(id: "alice") { done($0) } },
      accept: { $0.id == "alice" }
    )
    let profile = try XCTUnwrap(stored?.payload).decode(UserProfile.self)
    XCTAssertEqual(profile.fullName, "Alice Summers")
    XCTAssertEqual(profile.loginCount, 0)
  }

  func test_UpdateUser_PlaceholderEtag_RejectedAndUnchanged() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(
      pubnub,
      id: "alice",
      payload: UserProfile(fullName: "Alice Summers", email: "alice@example.com", loginCount: 12, isEmailVerified: false)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.update-user
    // Change selected fields, leaving every unaddressed field untouched
    pubnub.dataSync.updateUser(
      id: "alice",
      operations: [
        .replace(path: "/payload/email", value: "alice.summers@example.com"),
        .replace(path: "/payload/isEmailVerified", value: true),
        .replace(path: "/payload/loginCount", value: 13),
        .add(path: "/payload/nickname", value: "Ali")
      ],
      ifMatchesEtag: "3w5e111uk7djz" // Always provide the eTag from the most recent response
    ) { result in
      switch result {
      case let .success(user):
        print("The updated user: \(user)")
      case let .failure(error):
        print("Update user request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitUntil("the sample's request completed") {
      client.recorder.records(named: "Data Sync").count >= baseline + 1
    }
    docsWaitForPrint("the sample's result", in: capture) { $0.contains("Update user request failed") }
    let text = capture.stop()

    // The placeholder eTag does not match the stored record, so the service answers 412 and keeps the record unchanged.
    let request = client.recorder.records(named: "Data Sync").last
    XCTAssertEqual(request?.statusCode, 412,
      "DataSync: the update did not reach the service as a 412. Recorded: \(client.recorder.summary)")
    XCTAssertTrue(text.contains("If-Match precondition failed"),
      "DataSync: unexpected answer. Captured: \(DocsRedact.redact(text))")
    let stored = docsSettled(
      "DataSync: alice is unchanged after the rejected update",
      read: { done in pubnub.dataSync.getUser(id: "alice") { done($0) } },
      accept: { $0.id == "alice" }
    )
    let profile = try XCTUnwrap(stored?.payload).decode(UserProfile.self)
    XCTAssertEqual(profile.email, "alice@example.com")
    XCTAssertEqual(profile.loginCount, 12)
  }

  func test_RemoveUser_PlaceholderEtag_RejectedAndUnchanged() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(
      pubnub,
      id: "alice",
      payload: UserProfile(fullName: "Alice Summers", email: "alice@example.com", loginCount: 12, isEmailVerified: true)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.remove-user
    // Remove a user
    pubnub.dataSync.removeUser(
      id: "alice",
      ifMatchesEtag: "3w5e111uk7djz" // Always provide the eTag from the most recent response
    ) { result in
      switch result {
      case .success:
        print("The user was removed")
      case let .failure(error):
        print("Remove user request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitUntil("the sample's request completed") {
      client.recorder.records(named: "Data Sync").count >= baseline + 1
    }
    docsWaitForPrint("the sample's result", in: capture) { $0.contains("Remove user request failed") }
    let text = capture.stop()

    // The placeholder eTag does not match the stored record, so the service answers 412 and keeps the record unchanged.
    let request = client.recorder.records(named: "Data Sync").last
    XCTAssertEqual(request?.statusCode, 412,
      "DataSync: the remove did not reach the service as a 412. Recorded: \(client.recorder.summary)")
    XCTAssertTrue(text.contains("If-Match precondition failed"),
      "DataSync: unexpected answer. Captured: \(DocsRedact.redact(text))")
    let stored = docsSettled(
      "DataSync: alice still exists after the rejected remove",
      read: { done in pubnub.dataSync.getUser(id: "alice") { done($0) } },
      accept: { $0.id == "alice" }
    )
    XCTAssertEqual(stored?.id, "alice")
  }

  /// Creates a user, removes it after the test, and waits until a read returns it.
  private func seedUser(_ pubnub: PubNub, id: String, payload: JSONCodable? = nil) {
    docsCleanUpAfterTest("DataSync: remove user \(id)") { done in
      pubnub.dataSync.removeUser(id: id) { done($0) }
    }
    docsSetUp("DataSync: create user \(id)") { done in
      pubnub.dataSync.createUser(classVersion: 1, id: id, status: "active", payload: payload) { done($0) }
    }
    let readable = docsEventually(
      "DataSync: user \(id) is readable",
      read: { done in pubnub.dataSync.getUser(id: id) { done($0) } },
      accept: { $0.id == id }
    )
    XCTAssertNotNil(readable)
  }
}

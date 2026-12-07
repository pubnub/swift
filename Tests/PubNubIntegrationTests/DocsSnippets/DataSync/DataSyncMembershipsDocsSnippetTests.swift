//
//  DataSyncMembershipsDocsSnippetTests.swift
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

/// Live tests for the DataSync membership samples in `Snippets/DataSync/data-sync-memberships.swift`.
///
/// Each sample reads or writes memberships on the DataSync keyset and prints what it got. Each test seeds the
/// records it needs, asserts the request the sample made, and checks the printed result or the stored record.
/// The records a test seeds, and the ones its sample writes, are removed after the test.
final class DataSyncMembershipsDocsSnippetTests: XCTestCase {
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
      live.pubnub.dataSync.getMemberships(channelId: "general", limit: 1) { done($0) }
    }
    XCTAssertNotNil(listed)
    docsAssertRecorded("Data Sync", in: live.recorder)
  }

  func test_GetMemberships_SeededMembership_PrintsTheMembershipList() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(pubnub, id: "alice")
    seedChannel(pubnub, id: "general")
    seedMembership(
      pubnub,
      id: "general-alice",
      channelId: "general",
      userId: "alice",
      payload: MembershipDetails(role: "moderator", unreadCount: 0, isMuted: false)
    )
    let listed = docsSettled(
      "DataSync: general-alice is listed for general",
      read: { done in pubnub.dataSync.getMemberships(channelId: "general", limit: 20) { done($0) } },
      accept: { page in page.memberships.contains { $0.id == "general-alice" } }
    )
    XCTAssertNotNil(listed)
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.get-memberships
    // Retrieve the memberships of a channel
    pubnub.dataSync.getMemberships(channelId: "general", limit: 20) { result in
      switch result {
      case let .success((memberships, next)):
        print("The memberships: \(memberships)")
        print("The next page used for pagination: \(String(describing: next))")
      case let .failure(error):
        print("Get memberships request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, count: baseline + 1)
    docsWaitForPrint(containing: "The next page used for pagination", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("id: \"general-alice\""),
      "DataSync: the membership list has no general-alice. Captured: \(DocsRedact.redact(text))")
  }

  func test_GetUserMemberships_SeededMembership_PrintsTheChannelsOfAlice() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(pubnub, id: "alice")
    seedChannel(pubnub, id: "general")
    seedMembership(
      pubnub,
      id: "general-alice",
      channelId: "general",
      userId: "alice",
      payload: MembershipDetails(role: "moderator", unreadCount: 0, isMuted: false)
    )
    let listed = docsSettled(
      "DataSync: alice's membership is listed",
      read: { done in pubnub.dataSync.getMemberships(userId: "alice", limit: 20) { done($0) } },
      accept: { page in page.memberships.contains { $0.channelId == "general" } }
    )
    XCTAssertNotNil(listed)
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.get-user-memberships
    // Retrieve the channels a user belongs to
    pubnub.dataSync.getMemberships(userId: "alice", limit: 20) { result in
      switch result {
      case let .success((memberships, _)):
        print("The channels `alice` belongs to: \(memberships.map { $0.channelId })")
      case let .failure(error):
        print("Get memberships request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, count: baseline + 1)
    docsWaitForPrint(containing: "belongs to", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("belongs to: [\"general\"]"),
      "DataSync: alice's channels are not printed as general. Captured: \(DocsRedact.redact(text))")
  }

  func test_GetMembershipsFilterFast_SeededMemberships_ReportsUnknownPayloadField() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(pubnub, id: "alice")
    seedUser(pubnub, id: "bob")
    seedChannel(pubnub, id: "general")
    seedMembership(
      pubnub,
      id: "general-alice",
      channelId: "general",
      userId: "alice",
      payload: MembershipDetails(role: "moderator", unreadCount: 0, isMuted: false)
    )
    seedMembership(
      pubnub,
      id: "general-bob",
      channelId: "general",
      userId: "bob",
      payload: MembershipDetails(role: "member", unreadCount: 3, isMuted: false)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.get-memberships-filter-fast
    // Filter strongly consistent data, so a membership you just wrote is matched
    pubnub.dataSync.getMemberships(
      channelId: "general",
      limit: 20,
      filterFast: "role == \"moderator\""
    ) { result in
      switch result {
      case let .success((memberships, _)):
        print("The matching memberships: \(memberships)")
      case let .failure(error):
        print("Get memberships request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitUntil("the sample's request completed") {
      client.recorder.records(named: "Data Sync").count >= baseline + 1
    }
    docsWaitForPrint(containing: "Get memberships request failed with error", in: capture)
    let text = capture.stop()

    // The built-in class indexes no payload field, so the service rejects the filter and names the first unknown field.
    let request = client.recorder.records(named: "Data Sync").last
    XCTAssertEqual(request?.succeeded, false,
      "DataSync: the filter on role was not rejected. Recorded: \(client.recorder.summary)")
    XCTAssertTrue(
      text.contains("Unknown field: role."),
      "DataSync: the sample did not print the unknown field role. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("Known filterable fields"),
      "DataSync: the sample did not print the filterable fields. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_GetMembershipsFilter_SeededMemberships_ReportsUnknownPayloadField() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(pubnub, id: "alice")
    seedUser(pubnub, id: "bob")
    seedChannel(pubnub, id: "general")
    seedMembership(
      pubnub,
      id: "general-alice",
      channelId: "general",
      userId: "alice",
      payload: MembershipDetails(role: "moderator", unreadCount: 0, isMuted: false)
    )
    seedMembership(
      pubnub,
      id: "general-bob",
      channelId: "general",
      userId: "bob",
      payload: MembershipDetails(role: "member", unreadCount: 3, isMuted: false)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.get-memberships-filter
    // Filter eventually consistent data with the full expression language
    pubnub.dataSync.getMemberships(
      channelId: "general",
      limit: 20,
      filter: "role LIKE \"*mod*\""
    ) { result in
      switch result {
      case let .success((memberships, _)):
        print("The matching memberships: \(memberships)")
      case let .failure(error):
        print("Get memberships request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitUntil("the sample's request completed") {
      client.recorder.records(named: "Data Sync").count >= baseline + 1
    }
    docsWaitForPrint(containing: "Get memberships request failed with error", in: capture)
    let text = capture.stop()

    // The built-in class indexes no payload field, so the service rejects the filter and names the first unknown field.
    let request = client.recorder.records(named: "Data Sync").last
    XCTAssertEqual(request?.succeeded, false,
      "DataSync: the filter on role was not rejected. Recorded: \(client.recorder.summary)")
    XCTAssertTrue(
      text.contains("Unknown field: role."),
      "DataSync: the sample did not print the unknown field role. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("Known filterable fields"),
      "DataSync: the sample did not print the filterable fields. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_GetMembershipsPagination_SeededMemberships_PrintsEveryMembership() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(pubnub, id: "alice")
    seedUser(pubnub, id: "bob")
    seedChannel(pubnub, id: "general")
    seedMembership(
      pubnub,
      id: "general-alice",
      channelId: "general",
      userId: "alice",
      payload: MembershipDetails(role: "moderator", unreadCount: 0, isMuted: false)
    )
    seedMembership(
      pubnub,
      id: "general-bob",
      channelId: "general",
      userId: "bob",
      payload: MembershipDetails(role: "member", unreadCount: 3, isMuted: false)
    )
    let listed = docsSettled(
      "DataSync: general-alice and general-bob are listed",
      read: { done in pubnub.dataSync.getMemberships(channelId: "general", limit: 20) { done($0) } },
      accept: { page in Set(page.memberships.map(\.id)).isSuperset(of: ["general-alice", "general-bob"]) }
    )
    XCTAssertNotNil(listed)
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.get-memberships-pagination
    // Page through every membership, passing the cursor of each page into the next request
    func fetchMemberships(cursor: String? = nil) {
      pubnub.dataSync.getMemberships(
        channelId: "general",
        cursor: cursor,
        limit: 20
      ) { result in
        switch result {
        case let .success((memberships, next)):
          print("A page of memberships: \(memberships)")

          // Stop when the response has no next page
          if let next = next, next.hasNext {
            fetchMemberships(cursor: next.cursor)
          }
        case let .failure(error):
          print("Get memberships request failed with error: \(error.localizedDescription)")
        }
      }
    }

    fetchMemberships()
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, count: baseline + 1)
    docsWaitForPrint(containing: "A page of memberships", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("id: \"general-alice\""),
      "DataSync: general-alice is not on a printed page. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(text.contains("id: \"general-bob\""),
      "DataSync: general-bob is not on a printed page. Captured: \(DocsRedact.redact(text))")
  }

  func test_CreateMembership_MembershipDetails_StoresTheMembership() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(pubnub, id: "alice")
    seedChannel(pubnub, id: "general")
    docsCleanUpAfterTest("DataSync: remove membership general-alice") { done in
      pubnub.dataSync.removeMembership(id: "general-alice") { done($0) }
    }
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.create-membership
    // Add a user to a channel
    pubnub.dataSync.createMembership(
      channelId: "general",
      userId: "alice",
      classVersion: 1,
      id: "general-alice",
      status: "active",
      payload: MembershipDetails(role: "moderator", unreadCount: 0, isMuted: false)
    ) { result in
      switch result {
      case let .success(membership):
        print("The created membership: \(membership)")
      case let .failure(error):
        print("Create membership request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, count: baseline + 1)
    docsWaitForPrint(containing: "The created membership", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("id: \"general-alice\""),
      "DataSync: the created membership is not printed. Captured: \(DocsRedact.redact(text))")
    let stored = docsEventually(
      "DataSync: general-alice holds the created details",
      read: { done in pubnub.dataSync.getMembership(id: "general-alice") { done($0) } },
      accept: { $0.id == "general-alice" }
    )
    let details = try XCTUnwrap(stored?.payload).decode(MembershipDetails.self)
    XCTAssertEqual(details.role, "moderator")
    XCTAssertEqual(details.unreadCount, 0)
    XCTAssertFalse(details.isMuted)
  }

  func test_GetMembership_SeededMembership_PrintsTheDecodedDetails() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(pubnub, id: "alice")
    seedChannel(pubnub, id: "general")
    seedMembership(
      pubnub,
      id: "general-alice",
      channelId: "general",
      userId: "alice",
      payload: MembershipDetails(role: "moderator", unreadCount: 0, isMuted: false)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.get-membership
    // Retrieve a single membership by identifier, and decode its payload into your own type
    pubnub.dataSync.getMembership(id: "general-alice") { result in
      switch result {
      case let .success(membership):
        print("The membership for `\(membership.id)`: \(membership)")
        print("It joins channel `\(membership.channelId)` and user `\(membership.userId)`")
        print("Its eTag, used for optimistic concurrency: \(membership.eTag)")

        do {
          if let details = try membership.payload?.decode(MembershipDetails.self) {
            print("The member is a \(details.role) with \(details.unreadCount) unread messages")
            print("They muted the channel: \(details.isMuted)")
          } else {
            print("The membership has no stored payload")
          }
        } catch {
          print("Could not decode \(membership.className) version \(membership.classVersion)")
        }
      case let .failure(error):
        print("Get membership request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, count: baseline + 1)
    docsWaitForPrint(containing: "They muted the channel", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("It joins channel `general` and user `alice`"),
      "DataSync: the membership joins the wrong ids. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(text.contains("The member is a moderator with 0 unread messages"),
      "DataSync: the payload was not decoded. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(text.contains("They muted the channel: false"),
      "DataSync: the muted flag was not decoded. Captured: \(DocsRedact.redact(text))")
  }

  func test_SetMembership_PlaceholderEtag_RejectedAndUnchanged() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(pubnub, id: "alice")
    seedChannel(pubnub, id: "general")
    seedMembership(
      pubnub,
      id: "general-alice",
      channelId: "general",
      userId: "alice",
      payload: MembershipDetails(role: "moderator", unreadCount: 0, isMuted: false)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.set-membership
    // Replace every mutable field. Every field to keep must be sent back; an omitted field is cleared
    pubnub.dataSync.setMembership(
      id: "general-alice",
      classVersion: 1,
      status: "active",
      payload: MembershipDetails(role: "member", unreadCount: 7, isMuted: true),
      ifMatchesEtag: "3w5e111uk7djz" // Always provide the eTag from the most recent response
    ) { result in
      switch result {
      case let .success(membership):
        print("The set membership: \(membership)")
      case let .failure(error):
        print("Set membership request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitUntil("the sample's request completed") {
      client.recorder.records(named: "Data Sync").count >= baseline + 1
    }
    docsWaitForPrint("the sample's result", in: capture) { $0.contains("Set membership request failed") }
    let text = capture.stop()

    // The placeholder eTag does not match the stored record, so the service answers 412 and keeps the record unchanged.
    let request = client.recorder.records(named: "Data Sync").last
    XCTAssertEqual(request?.statusCode, 412,
      "DataSync: the set did not reach the service as a 412. Recorded: \(client.recorder.summary)")
    XCTAssertTrue(text.contains("If-Match precondition failed"),
      "DataSync: unexpected answer. Captured: \(DocsRedact.redact(text))")
    let stored = docsSettled(
      "DataSync: general-alice is unchanged after the rejected set",
      read: { done in pubnub.dataSync.getMembership(id: "general-alice") { done($0) } },
      accept: { $0.id == "general-alice" }
    )
    let details = try XCTUnwrap(stored?.payload).decode(MembershipDetails.self)
    XCTAssertEqual(details.role, "moderator")
    XCTAssertEqual(details.unreadCount, 0)
    XCTAssertFalse(details.isMuted)
  }

  func test_UpdateMembership_PlaceholderEtag_RejectedAndUnchanged() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(pubnub, id: "alice")
    seedChannel(pubnub, id: "general")
    seedMembership(
      pubnub,
      id: "general-alice",
      channelId: "general",
      userId: "alice",
      payload: MembershipDetails(role: "moderator", unreadCount: 4, isMuted: true)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.update-membership
    // Change selected fields, leaving every unaddressed field untouched.
    // A `Date` value is sent as an ISO 8601 string
    pubnub.dataSync.updateMembership(
      id: "general-alice",
      operations: [
        .replace(path: "/payload/role", value: "admin"),
        .replace(path: "/payload/unreadCount", value: 0),
        .replace(path: "/payload/isMuted", value: false),
        .add(path: "/payload/lastReadAt", value: Date())
      ],
      ifMatchesEtag: "3w5e111uk7djz" // Always provide the eTag from the most recent response
    ) { result in
      switch result {
      case let .success(membership):
        print("The updated membership: \(membership)")
      case let .failure(error):
        print("Update membership request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitUntil("the sample's request completed") {
      client.recorder.records(named: "Data Sync").count >= baseline + 1
    }
    docsWaitForPrint("the sample's result", in: capture) { $0.contains("Update membership request failed") }
    let text = capture.stop()

    // The placeholder eTag does not match the stored record, so the service answers 412 and keeps the record unchanged.
    let request = client.recorder.records(named: "Data Sync").last
    XCTAssertEqual(request?.statusCode, 412,
      "DataSync: the update did not reach the service as a 412. Recorded: \(client.recorder.summary)")
    XCTAssertTrue(text.contains("If-Match precondition failed"),
      "DataSync: unexpected answer. Captured: \(DocsRedact.redact(text))")
    let stored = docsSettled(
      "DataSync: general-alice is unchanged after the rejected update",
      read: { done in pubnub.dataSync.getMembership(id: "general-alice") { done($0) } },
      accept: { $0.id == "general-alice" }
    )
    let details = try XCTUnwrap(stored?.payload).decode(MembershipDetails.self)
    XCTAssertEqual(details.role, "moderator")
    XCTAssertEqual(details.unreadCount, 4)
    XCTAssertTrue(details.isMuted)
  }

  func test_RemoveMembership_PlaceholderEtag_RejectedAndUnchanged() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(pubnub, id: "alice")
    seedChannel(pubnub, id: "general")
    seedMembership(
      pubnub,
      id: "general-alice",
      channelId: "general",
      userId: "alice",
      payload: MembershipDetails(role: "moderator", unreadCount: 0, isMuted: false)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.remove-membership
    // Remove a user from a channel
    pubnub.dataSync.removeMembership(
      id: "general-alice",
      ifMatchesEtag: "3w5e111uk7djz" // Always provide the eTag from the most recent response
    ) { result in
      switch result {
      case .success:
        print("The membership was removed")
      case let .failure(error):
        print("Remove membership request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitUntil("the sample's request completed") {
      client.recorder.records(named: "Data Sync").count >= baseline + 1
    }
    docsWaitForPrint("the sample's result", in: capture) { $0.contains("Remove membership request failed") }
    let text = capture.stop()

    // The placeholder eTag does not match the stored record, so the service answers 412 and keeps the record unchanged.
    let request = client.recorder.records(named: "Data Sync").last
    XCTAssertEqual(request?.statusCode, 412,
      "DataSync: the remove did not reach the service as a 412. Recorded: \(client.recorder.summary)")
    XCTAssertTrue(text.contains("If-Match precondition failed"),
      "DataSync: unexpected answer. Captured: \(DocsRedact.redact(text))")
    let stored = docsSettled(
      "DataSync: general-alice still exists after the rejected remove",
      read: { done in pubnub.dataSync.getMembership(id: "general-alice") { done($0) } },
      accept: { $0.id == "general-alice" }
    )
    XCTAssertEqual(stored?.id, "general-alice")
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

  /// Creates a channel, removes it after the test, and waits until a read returns it.
  private func seedChannel(_ pubnub: PubNub, id: String, payload: JSONCodable? = nil) {
    docsCleanUpAfterTest("DataSync: remove channel \(id)") { done in
      pubnub.dataSync.removeChannel(id: id) { done($0) }
    }
    docsSetUp("DataSync: create channel \(id)") { done in
      pubnub.dataSync.createChannel(classVersion: 1, id: id, status: "active", payload: payload) { done($0) }
    }
    let readable = docsEventually(
      "DataSync: channel \(id) is readable",
      read: { done in pubnub.dataSync.getChannel(id: id) { done($0) } },
      accept: { $0.id == id }
    )
    XCTAssertNotNil(readable)
  }

  /// Creates a membership between `userId` and `channelId`, removes it after the test, and waits until a read returns it.
  private func seedMembership(
    _ pubnub: PubNub,
    id: String,
    channelId: String,
    userId: String,
    payload: JSONCodable
  ) {
    docsCleanUpAfterTest("DataSync: remove membership \(id)") { done in
      pubnub.dataSync.removeMembership(id: id) { done($0) }
    }
    docsSetUp("DataSync: create membership \(id)") { done in
      pubnub.dataSync.createMembership(
        channelId: channelId,
        userId: userId,
        classVersion: 1,
        id: id,
        status: "active",
        payload: payload
      ) { done($0) }
    }
    let readable = docsEventually(
      "DataSync: membership \(id) is readable",
      read: { done in pubnub.dataSync.getMembership(id: id) { done($0) } },
      accept: { $0.id == id }
    )
    XCTAssertNotNil(readable)
  }
}

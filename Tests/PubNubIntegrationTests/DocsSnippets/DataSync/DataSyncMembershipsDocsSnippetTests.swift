//
//  DataSyncMembershipsDocsSnippetTests.swift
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

import XCTest

/// Live tests for the DataSync membership samples of the docs.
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
    let recorderMark = live.recorder.mark()
    let listed = docsSetUp("DataSync: list with the live copy of the sample's configuration") { done in
      live.pubnub.dataSync.getMemberships(channelId: "general", limit: 1) { done($0) }
    }
    XCTAssertNotNil(listed)
    docsAssertRecorded("Data Sync", in: live.recorder, since: recorderMark)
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
      payload: MembershipDetails(unreadCount: 0, isMuted: false)
    )
    let listed = docsSettled(
      "DataSync: general-alice is listed for general",
      read: { done in pubnub.dataSync.getMemberships(channelId: "general", limit: 20) { done($0) } },
      accept: { page in page.memberships.contains { $0.id == "general-alice" } }
    )
    XCTAssertNotNil(listed)
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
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
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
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
      payload: MembershipDetails(unreadCount: 0, isMuted: false)
    )
    let listed = docsSettled(
      "DataSync: alice's membership is listed",
      read: { done in pubnub.dataSync.getMemberships(userId: "alice", limit: 20) { done($0) } },
      accept: { page in page.memberships.contains { $0.channelId == "general" } }
    )
    XCTAssertNotNil(listed)
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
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
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
    docsWaitForPrint(containing: "belongs to", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("belongs to: [\"general\"]"),
      "DataSync: alice's channels are not printed as general. Captured: \(DocsRedact.redact(text))")
  }

  func test_GetMembershipsFilterFast_ModeratorStatus_PrintsOnlyModerators() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(arranger.pubnub, id: "alice")
    seedUser(arranger.pubnub, id: "bob")
    seedChannel(arranger.pubnub, id: "general")
    seedMembership(
      arranger.pubnub,
      id: "general-alice",
      channelId: "general",
      userId: "alice",
      status: "moderator",
      payload: MembershipDetails(unreadCount: 0, isMuted: false)
    )
    seedMembership(
      arranger.pubnub,
      id: "general-bob",
      channelId: "general",
      userId: "bob",
      status: "member",
      payload: MembershipDetails(unreadCount: 3, isMuted: false)
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-memberships-filter-fast
    // Filter strongly consistent data, so a membership you just wrote is matched.
    // Membership payload fields are never indexed, so the role is stored in the built-in status field
    pubnub.dataSync.getMemberships(
      channelId: "general",
      limit: 20,
      filterFast: "status == \"moderator\""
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
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
    docsWaitForPrint(containing: "The matching memberships", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("id: \"general-alice\""),
      "DataSync: the moderator membership general-alice is not in the filter result. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertFalse(
      text.contains("id: \"general-bob\""),
      "DataSync: general-bob, whose status does not match, is in the filter result. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_GetMembershipsFilter_StatusLikeMod_PrintsMatchingMemberships() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(arranger.pubnub, id: "alice")
    seedUser(arranger.pubnub, id: "bob")
    seedChannel(arranger.pubnub, id: "general")
    seedMembership(
      arranger.pubnub,
      id: "general-alice",
      channelId: "general",
      userId: "alice",
      status: "moderator",
      payload: MembershipDetails(unreadCount: 0, isMuted: false)
    )
    seedMembership(
      arranger.pubnub,
      id: "general-bob",
      channelId: "general",
      userId: "bob",
      status: "member",
      payload: MembershipDetails(unreadCount: 3, isMuted: false)
    )
    let listed = docsSettled(
      "DataSync: general-alice matches status LIKE *mod* before the sample reads",
      read: { done in
        arranger.pubnub.dataSync.getMemberships(channelId: "general", limit: 20, filter: "status LIKE \"*mod*\"") { done($0) }
      },
      accept: { page in page.memberships.contains { $0.id == "general-alice" } }
    )
    XCTAssertNotNil(listed)
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-memberships-filter
    // Filter eventually consistent data with the full expression language.
    // status is a built-in field, so it can hold the role and be matched with LIKE
    pubnub.dataSync.getMemberships(
      channelId: "general",
      limit: 20,
      filter: "status LIKE \"*mod*\""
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
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
    docsWaitForPrint(containing: "The matching memberships", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("id: \"general-alice\""),
      "DataSync: the moderator membership general-alice is not in the filter result. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertFalse(
      text.contains("id: \"general-bob\""),
      "DataSync: general-bob, whose status does not match, is in the filter result. Captured: \(DocsRedact.redact(text))"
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
      payload: MembershipDetails(unreadCount: 0, isMuted: false)
    )
    seedMembership(
      pubnub,
      id: "general-bob",
      channelId: "general",
      userId: "bob",
      payload: MembershipDetails(unreadCount: 3, isMuted: false)
    )
    let listed = docsSettled(
      "DataSync: general-alice and general-bob are listed",
      read: { done in pubnub.dataSync.getMemberships(channelId: "general", limit: 20) { done($0) } },
      accept: { page in Set(page.memberships.map(\.id)).isSuperset(of: ["general-alice", "general-bob"]) }
    )
    XCTAssertNotNil(listed)
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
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
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
    docsWaitForPrint(containing: "A page of memberships", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("id: \"general-alice\""),
      "DataSync: general-alice is not on a printed page. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(text.contains("id: \"general-bob\""),
      "DataSync: general-bob is not on a printed page. Captured: \(DocsRedact.redact(text))")
  }

  func test_CreateMembership_ModeratorStatus_StoresTheMembership() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let arranger = try docsClient(.datasync)
    seedUser(arranger.pubnub, id: "alice")
    seedChannel(arranger.pubnub, id: "general")
    docsCleanUpAfterTest("DataSync: remove membership general-alice") { done in
      pubnub.dataSync.removeMembership(id: "general-alice") { done($0) }
    }
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.create-membership
    // Add a user to a channel as a moderator. The status holds the role
    pubnub.dataSync.createMembership(
      channelId: "general",
      userId: "alice",
      classVersion: 1,
      id: "general-alice",
      status: "moderator",
      payload: MembershipDetails(unreadCount: 0, isMuted: false)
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
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
    docsWaitForPrint(containing: "The created membership", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("id: \"general-alice\""),
      "DataSync: the created membership is not printed. Captured: \(DocsRedact.redact(text))"
    )
    let stored = docsEventually(
      "DataSync: general-alice holds the moderator status",
      read: { done in pubnub.dataSync.getMembership(id: "general-alice") { done($0) } },
      accept: { $0.id == "general-alice" && $0.status == "moderator" }
    )
    let details = try XCTUnwrap(stored?.payload).decode(MembershipDetails.self)
    XCTAssertEqual(details.unreadCount, 0)
    XCTAssertFalse(details.isMuted)
  }

  func test_GetMembership_StatusHoldsRole_PrintsStatusAndDetails() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(arranger.pubnub, id: "alice")
    seedChannel(arranger.pubnub, id: "general")
    seedMembership(
      arranger.pubnub,
      id: "general-alice",
      channelId: "general",
      userId: "alice",
      status: "moderator",
      payload: MembershipDetails(unreadCount: 0, isMuted: false)
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-membership
    // Retrieve a single membership by identifier, and decode its payload into your own type
    pubnub.dataSync.getMembership(id: "general-alice") { result in
      switch result {
      case let .success(membership):
        print("The membership for `\(membership.id)`: \(membership)")
        print("It joins channel `\(membership.channelId)` and user `\(membership.userId)`")
        print("Its status, which holds the role: \(membership.status ?? "not set")")
        print("Its eTag, used for optimistic concurrency: \(membership.eTag)")

        do {
          if let details = try membership.payload?.decode(MembershipDetails.self) {
            print("The member has \(details.unreadCount) unread messages")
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
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
    docsWaitForPrint(containing: "They muted the channel", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("Its status, which holds the role: moderator"),
      "DataSync: the status was not printed as the role. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("The member has 0 unread messages"),
      "DataSync: the decoded unread count was not printed. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("They muted the channel: false"),
      "DataSync: the decoded muted flag was not printed. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertFalse(
      text.contains("Could not decode"),
      "DataSync: the stored details did not decode. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_SetMembership_FetchedEtag_StoresMemberStatus() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(arranger.pubnub, id: "alice")
    seedChannel(arranger.pubnub, id: "general")
    let seeded = try XCTUnwrap(
      seedMembership(
        arranger.pubnub,
        id: "general-alice",
        channelId: "general",
        userId: "alice",
        status: "moderator",
        payload: MembershipDetails(unreadCount: 0, isMuted: false)
      )
    )
    let stale = seeded.eTag

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.set-membership
    // Get the membership first, so its eTag matches the latest version
    pubnub.dataSync.getMembership(id: "general-alice") { result in
      switch result {
      case let .success(membership):
        // The status holds the role, so get-memberships-filter matches it
        pubnub.dataSync.setMembership(
          id: "general-alice",
          classVersion: 1,
          status: "member",
          payload: MembershipDetails(unreadCount: 7, isMuted: true),
          ifMatchesEtag: membership.eTag
        ) { result in
          switch result {
          case let .success(updated):
            print("The set membership: \(updated)")
          case let .failure(error):
            print("Set membership request failed with error: \(error.localizedDescription)")
          }
        }
      case let .failure(error):
        print("Get membership request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark, count: 2)
    let stored = docsSettled(
      "DataSync: general-alice holds the member status",
      read: { done in arranger.pubnub.dataSync.getMembership(id: "general-alice") { done($0) } },
      accept: { $0.status == "member" }
    )
    let details = try XCTUnwrap(stored?.payload).decode(MembershipDetails.self)
    XCTAssertEqual(details.unreadCount, 7)
    XCTAssertTrue(details.isMuted)

    // The eTag from before the sample no longer matches the record, so the service refuses the same write
    let baseline = arranger.recorder.records(named: "Data Sync").count
    arranger.pubnub.dataSync.setMembership(
      id: "general-alice",
      classVersion: 1,
      status: "member",
      payload: MembershipDetails(unreadCount: 7, isMuted: true),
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

  func test_UpdateMembership_FetchedEtag_PromotesToModerator() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(arranger.pubnub, id: "alice")
    seedChannel(arranger.pubnub, id: "general")
    let seeded = try XCTUnwrap(
      seedMembership(
        arranger.pubnub,
        id: "general-alice",
        channelId: "general",
        userId: "alice",
        status: "member",
        payload: MembershipDetails(unreadCount: 3, isMuted: false)
      )
    )
    let stale = seeded.eTag

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.update-membership
    // Get the membership first, so its eTag matches the latest version
    pubnub.dataSync.getMembership(id: "general-alice") { result in
      switch result {
      case let .success(membership):
        pubnub.dataSync.updateMembership(
          id: "general-alice",
          operations: [
            .replace(path: "/status", value: "moderator"),
            .replace(path: "/payload/unreadCount", value: 0),
            .replace(path: "/payload/isMuted", value: false),
            .add(path: "/payload/lastReadAt", value: Date())
          ],
          ifMatchesEtag: membership.eTag
        ) { result in
          switch result {
          case let .success(updated):
            print("The updated membership: \(updated)")
          case let .failure(error):
            print("Update membership request failed with error: \(error.localizedDescription)")
          }
        }
      case let .failure(error):
        print("Get membership request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark, count: 2)
    let stored = docsSettled(
      "DataSync: general-alice holds the moderator status",
      read: { done in arranger.pubnub.dataSync.getMembership(id: "general-alice") { done($0) } },
      accept: { $0.status == "moderator" }
    )
    let details = try XCTUnwrap(stored?.payload).decode(MembershipDetails.self)
    XCTAssertEqual(details.unreadCount, 0)
    XCTAssertFalse(details.isMuted)

    // The eTag from before the sample no longer matches the record, so the service refuses the same write
    let baseline = arranger.recorder.records(named: "Data Sync").count
    arranger.pubnub.dataSync.updateMembership(
      id: "general-alice",
      operations: [.replace(path: "/payload/unreadCount", value: 9)],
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

  func test_RemoveMembership_FetchedEtag_RemovesMembership() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedUser(arranger.pubnub, id: "alice")
    seedChannel(arranger.pubnub, id: "general")
    seedMembership(
      arranger.pubnub,
      id: "general-alice",
      channelId: "general",
      userId: "alice",
      status: "member",
      payload: MembershipDetails(unreadCount: 3, isMuted: false)
    )

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.remove-membership
    // Get the membership first, so its eTag matches the latest version
    pubnub.dataSync.getMembership(id: "general-alice") { result in
      switch result {
      case let .success(membership):
        pubnub.dataSync.removeMembership(
          id: "general-alice",
          ifMatchesEtag: membership.eTag
        ) { result in
          switch result {
          case .success:
            print("The membership was removed")
          case let .failure(error):
            print("Remove membership request failed with error: \(error.localizedDescription)")
          }
        }
      case let .failure(error):
        print("Get membership request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark, count: 2)
    let gone: Bool? = docsEventually(
      "DataSync: general-alice is removed",
      read: { done in
        arranger.pubnub.dataSync.getMembership(id: "general-alice") { result in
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
    XCTAssertEqual(gone, true, "DataSync: general-alice is still readable after the sample removed it")
  }

  /// Creates a user, removes it after the test, and waits until a read returns it.
  private func seedUser(_ pubnub: PubNub, id: String, payload: JSONCodable? = nil) {
    docsCleanUpAfterTest("DataSync: remove user \(id)") { done in
      pubnub.dataSync.removeUser(id: id) { done($0) }
    }
    docsSetUp("DataSync: create user \(id)", retry: .create(recover: { done in
      pubnub.dataSync.getUser(id: id) { done($0) }
    })) { done in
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
    docsSetUp("DataSync: create channel \(id)", retry: .create(recover: { done in
      pubnub.dataSync.getChannel(id: id) { done($0) }
    })) { done in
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
  @discardableResult
  private func seedMembership(
    _ pubnub: PubNub,
    id: String,
    channelId: String,
    userId: String,
    status: String = "active",
    payload: JSONCodable
  ) -> PubNubDataSyncMembership? {
    docsCleanUpAfterTest("DataSync: remove membership \(id)") { done in
      pubnub.dataSync.removeMembership(id: id) { done($0) }
    }
    docsSetUp("DataSync: create membership \(id)", retry: .create(recover: { done in
      pubnub.dataSync.getMembership(id: id) { done($0) }
    })) { done in
      pubnub.dataSync.createMembership(
        channelId: channelId,
        userId: userId,
        classVersion: 1,
        id: id,
        status: status,
        payload: payload
      ) { done($0) }
    }
    return docsEventually(
      "DataSync: membership \(id) is readable",
      read: { done in pubnub.dataSync.getMembership(id: id) { done($0) } },
      accept: { $0.id == id }
    )
  }
}

//
//  DataSyncChannelsDocsSnippetTests.swift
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

/// Live tests for the DataSync channel samples of the docs.
///
/// Each sample reads or writes channels on the DataSync keyset and prints what it got. Each test seeds the
/// records it needs, asserts the request the sample made, and checks the printed result or the stored record.
/// The records a test seeds, and the ones its sample writes, are removed after the test.
final class DataSyncChannelsDocsSnippetTests: XCTestCase {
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
      live.pubnub.dataSync.getChannels(limit: 1) { done($0) }
    }
    XCTAssertNotNil(listed)
    docsAssertRecorded("Data Sync", in: live.recorder, since: recorderMark)
  }

  func test_GetChannels_SeededChannel_PrintsTheChannelList() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedChannel(
      pubnub,
      id: "general",
      payload: ChannelDetails(name: "General", topic: "Company-wide announcements", retentionDays: 30, type: "public")
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-channels
    // Retrieve a page of channels
    pubnub.dataSync.getChannels(limit: 20) { result in
      switch result {
      case let .success((channels, next)):
        print("The channels: \(channels)")
        print("The next page used for pagination: \(String(describing: next))")
      case let .failure(error):
        print("Get channels request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
    docsWaitForPrint(containing: "The next page used for pagination", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("id: \"general\""),
      "DataSync: the channel list has no general. Captured: \(DocsRedact.redact(text))")
  }

  func test_GetChannelsFilterFast_PublicType_PrintsOnlyPublicChannels() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedChannel(
      arranger.pubnub,
      id: "general",
      payload: ChannelDetails(
        name: "General announcements",
        topic: "Company-wide announcements",
        retentionDays: 30,
        type: "public"
      )
    )
    seedChannel(
      arranger.pubnub,
      id: "random",
      payload: ChannelDetails(name: "Random", topic: "Water cooler talk", retentionDays: 90, type: "private")
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-channels-filter-fast
    // Filter strongly consistent data, so a channel you just wrote is matched.
    // type is a built-in field, which the app sets to "public" or "private"
    pubnub.dataSync.getChannels(
      limit: 20,
      filterFast: "type == \"public\""
    ) { result in
      switch result {
      case let .success((channels, _)):
        print("The matching channels: \(channels)")
      case let .failure(error):
        print("Get channels request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
    docsWaitForPrint(containing: "The matching channels", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("id: \"general\""),
      "DataSync: the public channel general is not in the filter result. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertFalse(
      text.contains("id: \"random\""),
      "DataSync: the private channel random matched type == public. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_GetChannelsFilter_NameContainsAnnouncements_PrintsMatchingChannels() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedChannel(
      arranger.pubnub,
      id: "general",
      payload: ChannelDetails(
        name: "General announcements",
        topic: "Company-wide announcements",
        retentionDays: 30,
        type: "public"
      )
    )
    seedChannel(
      arranger.pubnub,
      id: "random",
      payload: ChannelDetails(name: "Random", topic: "Water cooler talk", retentionDays: 90, type: "private")
    )
    let listed = docsSettled(
      "DataSync: general matches name LIKE *announcements* before the sample reads",
      read: { done in arranger.pubnub.dataSync.getChannels(limit: 20, filter: "name LIKE \"*announcements*\"") { done($0) } },
      accept: { page in page.channels.contains { $0.id == "general" } }
    )
    XCTAssertNotNil(listed)
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-channels-filter
    // Filter eventually consistent data with the full expression language.
    // name is the built-in property at /payload/name, so the channel name carries the subject
    pubnub.dataSync.getChannels(
      limit: 20,
      filter: "name LIKE \"*announcements*\""
    ) { result in
      switch result {
      case let .success((channels, _)):
        print("The matching channels: \(channels)")
      case let .failure(error):
        print("Get channels request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
    docsWaitForPrint(containing: "The matching channels", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("id: \"general\""),
      "DataSync: the channel general, whose name matches, is not in the filter result. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertFalse(
      text.contains("id: \"random\""),
      "DataSync: the channel random, whose name does not match, is in the filter result. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_GetChannelsPagination_SeededChannels_PrintsEveryChannel() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedChannel(
      pubnub,
      id: "general",
      payload: ChannelDetails(name: "General", topic: "Company-wide announcements", retentionDays: 30, type: "public")
    )
    seedChannel(
      pubnub,
      id: "random",
      payload: ChannelDetails(name: "Random", topic: "Water cooler talk", retentionDays: 90, type: "private")
    )
    let listed = docsSettled(
      "DataSync: general and random are listed",
      read: { done in pubnub.dataSync.getChannels(limit: 20) { done($0) } },
      accept: { page in Set(page.channels.map(\.id)).isSuperset(of: ["general", "random"]) }
    )
    XCTAssertNotNil(listed)
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-channels-pagination
    // Page through every channel, passing the cursor of each page into the next request
    func fetchChannels(cursor: String? = nil) {
      pubnub.dataSync.getChannels(
        cursor: cursor,
        limit: 20
      ) { result in
        switch result {
        case let .success((channels, next)):
          print("A page of channels: \(channels)")

          // Stop when the response has no next page
          if let next = next, next.hasNext {
            fetchChannels(cursor: next.cursor)
          }
        case let .failure(error):
          print("Get channels request failed with error: \(error.localizedDescription)")
        }
      }
    }

    fetchChannels()
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
    docsWaitForPrint(containing: "A page of channels", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("id: \"general\""),
      "DataSync: general is not on a printed page. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(text.contains("id: \"random\""),
      "DataSync: random is not on a printed page. Captured: \(DocsRedact.redact(text))")
  }

  func test_CreateChannel_PublicType_StoresTheDetails() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("DataSync: remove channel general") { done in
      pubnub.dataSync.removeChannel(id: "general") { done($0) }
    }
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.create-channel
    // Create a public channel. The type is "public" or "private"
    pubnub.dataSync.createChannel(
      classVersion: 1,
      id: "general",
      status: "active",
      payload: ChannelDetails(
        name: "General announcements",
        topic: "Company-wide announcements",
        retentionDays: 30,
        type: "public"
      )
    ) { result in
      switch result {
      case let .success(channel):
        print("The created channel: \(channel)")
      case let .failure(error):
        print("Create channel request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
    docsWaitForPrint(containing: "The created channel", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("id: \"general\""),
      "DataSync: the created channel is not printed. Captured: \(DocsRedact.redact(text))"
    )
    let stored = docsEventually(
      "DataSync: general holds the public details",
      read: { done in pubnub.dataSync.getChannel(id: "general") { done($0) } },
      accept: { $0.id == "general" && storedChannelType($0) == "public" }
    )
    let details = try XCTUnwrap(stored?.payload).decode(ChannelDetails.self)
    XCTAssertEqual(details.name, "General announcements")
    XCTAssertEqual(details.topic, "Company-wide announcements")
    XCTAssertEqual(details.retentionDays, 30)
    XCTAssertEqual(details.type, "public")
  }

  func test_GetChannel_TypeField_PrintsTheDecodedType() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedChannel(
      arranger.pubnub,
      id: "general",
      payload: ChannelDetails(
        name: "General announcements",
        topic: "Company-wide announcements",
        retentionDays: 30,
        type: "public"
      )
    )
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.get-channel
    // Retrieve a single channel by identifier, and decode its payload into your own type
    pubnub.dataSync.getChannel(id: "general") { result in
      switch result {
      case let .success(channel):
        print("The channel for `\(channel.id)`: \(channel)")
        print("Its eTag, used for optimistic concurrency: \(channel.eTag)")

        do {
          if let details = try channel.payload?.decode(ChannelDetails.self) {
            print("\(details.name) discusses \(details.topic)")
            print("It keeps messages for \(details.retentionDays) days, and its type is \(details.type)")
          } else {
            print("The channel has no stored payload")
          }
        } catch {
          print("Could not decode \(channel.className) version \(channel.classVersion) for channel \(channel.id): \(error)")
        }
      case let .failure(error):
        print("Get channel request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark)
    docsWaitForPrint(containing: "and its type is", in: capture)
    let text = capture.stop()
    XCTAssertTrue(
      text.contains("General announcements discusses Company-wide announcements"),
      "DataSync: the channel details were not decoded. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("It keeps messages for 30 days, and its type is public"),
      "DataSync: the type field was not decoded. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertFalse(
      text.contains("Could not decode"),
      "DataSync: the stored details did not decode. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_SetChannel_FetchedEtag_StoresRenamedPublicChannel() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let seeded = try XCTUnwrap(
      seedChannel(
        arranger.pubnub,
        id: "general",
        payload: ChannelDetails(name: "General", topic: "Company-wide announcements", retentionDays: 30, type: "private")
      )
    )
    let stale = seeded.eTag

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.set-channel
    // Get the channel first, so its eTag matches the latest version
    pubnub.dataSync.getChannel(id: "general") { result in
      switch result {
      case let .success(channel):
        // The name carries the subject, so get-channels-filter matches it
        pubnub.dataSync.setChannel(
          id: "general",
          classVersion: 1,
          status: "active",
          payload: ChannelDetails(
            name: "General announcements",
            topic: "All-hands announcements",
            retentionDays: 90,
            type: "public"
          ),
          ifMatchesEtag: channel.eTag
        ) { result in
          switch result {
          case let .success(updated):
            print("The set channel: \(updated)")
          case let .failure(error):
            print("Set channel request failed with error: \(error.localizedDescription)")
          }
        }
      case let .failure(error):
        print("Get channel request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark, count: 2)
    let stored = docsSettled(
      "DataSync: general holds the public details",
      read: { done in arranger.pubnub.dataSync.getChannel(id: "general") { done($0) } },
      accept: { storedChannelType($0) == "public" }
    )
    let details = try XCTUnwrap(stored?.payload).decode(ChannelDetails.self)
    XCTAssertEqual(details.name, "General announcements")
    XCTAssertEqual(details.topic, "All-hands announcements")
    XCTAssertEqual(details.retentionDays, 90)
    XCTAssertEqual(details.type, "public")

    // The eTag from before the sample no longer matches the record, so the service refuses the same write
    let baseline = arranger.recorder.records(named: "Data Sync").count
    arranger.pubnub.dataSync.setChannel(
      id: "general",
      classVersion: 1,
      status: "active",
      payload: ChannelDetails(name: "General", topic: "Company-wide announcements", retentionDays: 30, type: "private"),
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

  func test_UpdateChannel_FetchedEtag_PatchesTypeToPrivate() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    let seeded = try XCTUnwrap(
      seedChannel(
        arranger.pubnub,
        id: "general",
        payload: ChannelDetails(
          name: "General announcements",
          topic: "Company-wide announcements",
          retentionDays: 30,
          type: "public"
        )
      )
    )
    let stale = seeded.eTag

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.update-channel
    // Get the channel first, so its eTag matches the latest version
    pubnub.dataSync.getChannel(id: "general") { result in
      switch result {
      case let .success(channel):
        pubnub.dataSync.updateChannel(
          id: "general",
          operations: [
            .replace(path: "/payload/topic", value: "Company announcements"),
            .replace(path: "/payload/retentionDays", value: 365),
            .replace(path: "/payload/type", value: "private"),
            .add(path: "/payload/archivedAt", value: "2026-08-11")
          ],
          ifMatchesEtag: channel.eTag
        ) { result in
          switch result {
          case let .success(updated):
            print("The updated channel: \(updated)")
          case let .failure(error):
            print("Update channel request failed with error: \(error.localizedDescription)")
          }
        }
      case let .failure(error):
        print("Get channel request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark, count: 2)
    let stored = docsSettled(
      "DataSync: general holds the patched type",
      read: { done in arranger.pubnub.dataSync.getChannel(id: "general") { done($0) } },
      accept: { storedChannelType($0) == "private" }
    )
    let details = try XCTUnwrap(stored?.payload).decode(ChannelDetails.self)
    XCTAssertEqual(details.name, "General announcements")
    XCTAssertEqual(details.topic, "Company announcements")
    XCTAssertEqual(details.retentionDays, 365)
    XCTAssertEqual(details.type, "private")

    // The eTag from before the sample no longer matches the record, so the service refuses the same write
    let baseline = arranger.recorder.records(named: "Data Sync").count
    arranger.pubnub.dataSync.updateChannel(
      id: "general",
      operations: [.replace(path: "/payload/retentionDays", value: 7)],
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

  func test_RemoveChannel_FetchedEtag_RemovesChannel() throws {
    // Arrange
    let arranger = try docsClient(.datasync)
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedChannel(
      arranger.pubnub,
      id: "general",
      payload: ChannelDetails(
        name: "General announcements",
        topic: "Company-wide announcements",
        retentionDays: 30,
        type: "public"
      )
    )

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.remove-channel
    // Get the channel first, so its eTag matches the latest version
    pubnub.dataSync.getChannel(id: "general") { result in
      switch result {
      case let .success(channel):
        pubnub.dataSync.removeChannel(
          id: "general",
          ifMatchesEtag: channel.eTag
        ) { result in
          switch result {
          case .success:
            print("The channel was removed")
          case let .failure(error):
            print("Remove channel request failed with error: \(error.localizedDescription)")
          }
        }
      case let .failure(error):
        print("Get channel request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsAssertRecorded("Data Sync", in: client.recorder, since: recorderMark, count: 2)
    let gone: Bool? = docsEventually(
      "DataSync: general is removed",
      read: { done in
        arranger.pubnub.dataSync.getChannel(id: "general") { result in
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
    XCTAssertEqual(gone, true, "DataSync: general is still readable after the sample removed it")
  }

  /// Creates a channel, removes it after the test, and waits until a read returns it.
  @discardableResult
  private func seedChannel(_ pubnub: PubNub, id: String, payload: JSONCodable? = nil) -> PubNubDataSyncChannel? {
    docsCleanUpAfterTest("DataSync: remove channel \(id)") { done in
      pubnub.dataSync.removeChannel(id: id) { done($0) }
    }
    docsSetUp("DataSync: create channel \(id)", retry: .create(recover: { done in
      pubnub.dataSync.getChannel(id: id) { done($0) }
    })) { done in
      pubnub.dataSync.createChannel(classVersion: 1, id: id, status: "active", payload: payload) { done($0) }
    }
    return docsEventually(
      "DataSync: channel \(id) is readable",
      read: { done in pubnub.dataSync.getChannel(id: id) { done($0) } },
      accept: { $0.id == id }
    )
  }
}

/// The `type` stored in a channel's payload, or `nil` when the payload does not decode as channel details.
private func storedChannelType(_ channel: PubNubDataSyncChannel) -> String? {
  try? channel.payload?.decode(ChannelDetails.self).type
}

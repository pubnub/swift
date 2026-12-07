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
import PubNubSDK
import XCTest

/// Live tests for the DataSync channel samples in `Snippets/DataSync/data-sync-channels.swift`.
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
    let listed = docsSetUp("DataSync: list with the live copy of the sample's configuration") { done in
      live.pubnub.dataSync.getChannels(limit: 1) { done($0) }
    }
    XCTAssertNotNil(listed)
    docsAssertRecorded("Data Sync", in: live.recorder)
  }

  func test_GetChannels_SeededChannel_PrintsTheChannelList() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedChannel(
      pubnub,
      id: "general",
      payload: ChannelDetails(name: "General", topic: "Company-wide announcements", retentionDays: 30, isPrivate: false)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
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
    docsAssertRecorded("Data Sync", in: client.recorder, count: baseline + 1)
    docsWaitForPrint(containing: "The next page used for pagination", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("id: \"general\""),
      "DataSync: the channel list has no general. Captured: \(DocsRedact.redact(text))")
  }

  func test_GetChannelsFilterFast_SeededChannels_ReportsUnknownPayloadField() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedChannel(
      pubnub,
      id: "general",
      payload: ChannelDetails(name: "General", topic: "Company-wide announcements", retentionDays: 30, isPrivate: false)
    )
    seedChannel(
      pubnub,
      id: "random",
      payload: ChannelDetails(name: "Random", topic: "Water cooler talk", retentionDays: 90, isPrivate: true)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.get-channels-filter-fast
    // Filter strongly consistent data, so a channel you just wrote is matched
    pubnub.dataSync.getChannels(
      limit: 20,
      filterFast: "isPrivate == false && retentionDays <= 30"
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
    docsWaitUntil("the sample's request completed") {
      client.recorder.records(named: "Data Sync").count >= baseline + 1
    }
    docsWaitForPrint(containing: "Get channels request failed with error", in: capture)
    let text = capture.stop()

    // The built-in class indexes no payload field, so the service rejects the filter and names the first unknown field.
    let request = client.recorder.records(named: "Data Sync").last
    XCTAssertEqual(request?.succeeded, false,
      "DataSync: the filter on isPrivate was not rejected. Recorded: \(client.recorder.summary)")
    XCTAssertTrue(
      text.contains("Unknown field: isPrivate."),
      "DataSync: the sample did not print the unknown field isPrivate. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("Known filterable fields"),
      "DataSync: the sample did not print the filterable fields. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_GetChannelsFilter_SeededChannels_ReportsUnknownPayloadField() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedChannel(
      pubnub,
      id: "general",
      payload: ChannelDetails(name: "General", topic: "Company-wide announcements", retentionDays: 30, isPrivate: false)
    )
    seedChannel(
      pubnub,
      id: "random",
      payload: ChannelDetails(name: "Random", topic: "Water cooler talk", retentionDays: 90, isPrivate: true)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.get-channels-filter
    // Filter eventually consistent data with the full expression language
    pubnub.dataSync.getChannels(
      limit: 20,
      filter: "topic LIKE \"*announcements*\""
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
    docsWaitUntil("the sample's request completed") {
      client.recorder.records(named: "Data Sync").count >= baseline + 1
    }
    docsWaitForPrint(containing: "Get channels request failed with error", in: capture)
    let text = capture.stop()

    // The built-in class indexes no payload field, so the service rejects the filter and names the first unknown field.
    let request = client.recorder.records(named: "Data Sync").last
    XCTAssertEqual(request?.succeeded, false,
      "DataSync: the filter on topic was not rejected. Recorded: \(client.recorder.summary)")
    XCTAssertTrue(
      text.contains("Unknown field: topic."),
      "DataSync: the sample did not print the unknown field topic. Captured: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("Known filterable fields"),
      "DataSync: the sample did not print the filterable fields. Captured: \(DocsRedact.redact(text))"
    )
  }

  func test_GetChannelsPagination_SeededChannels_PrintsEveryChannel() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedChannel(
      pubnub,
      id: "general",
      payload: ChannelDetails(name: "General", topic: "Company-wide announcements", retentionDays: 30, isPrivate: false)
    )
    seedChannel(
      pubnub,
      id: "random",
      payload: ChannelDetails(name: "Random", topic: "Water cooler talk", retentionDays: 90, isPrivate: true)
    )
    let listed = docsSettled(
      "DataSync: general and random are listed",
      read: { done in pubnub.dataSync.getChannels(limit: 20) { done($0) } },
      accept: { page in Set(page.channels.map(\.id)).isSuperset(of: ["general", "random"]) }
    )
    XCTAssertNotNil(listed)
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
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
    docsAssertRecorded("Data Sync", in: client.recorder, count: baseline + 1)
    docsWaitForPrint(containing: "A page of channels", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("id: \"general\""),
      "DataSync: general is not on a printed page. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(text.contains("id: \"random\""),
      "DataSync: random is not on a printed page. Captured: \(DocsRedact.redact(text))")
  }

  func test_CreateChannel_ChannelDetails_StoresTheDetails() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("DataSync: remove channel general") { done in
      pubnub.dataSync.removeChannel(id: "general") { done($0) }
    }
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.create-channel
    // Create a channel
    pubnub.dataSync.createChannel(
      classVersion: 1,
      id: "general",
      status: "active",
      payload: ChannelDetails(
        name: "General",
        topic: "Company-wide announcements",
        retentionDays: 30,
        isPrivate: false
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
    docsAssertRecorded("Data Sync", in: client.recorder, count: baseline + 1)
    docsWaitForPrint(containing: "The created channel", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("id: \"general\""),
      "DataSync: the created channel is not printed. Captured: \(DocsRedact.redact(text))")
    let stored = docsEventually(
      "DataSync: general holds the created details",
      read: { done in pubnub.dataSync.getChannel(id: "general") { done($0) } },
      accept: { $0.id == "general" }
    )
    let details = try XCTUnwrap(stored?.payload).decode(ChannelDetails.self)
    XCTAssertEqual(details.name, "General")
    XCTAssertEqual(details.topic, "Company-wide announcements")
    XCTAssertEqual(details.retentionDays, 30)
    XCTAssertFalse(details.isPrivate)
  }

  func test_GetChannel_SeededDetails_PrintsTheDecodedDetails() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedChannel(
      pubnub,
      id: "general",
      payload: ChannelDetails(name: "General", topic: "Company-wide announcements", retentionDays: 30, isPrivate: false)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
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
            print("It keeps messages for \(details.retentionDays) days, and is private: \(details.isPrivate)")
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
    docsAssertRecorded("Data Sync", in: client.recorder, count: baseline + 1)
    docsWaitForPrint(containing: "and is private", in: capture)
    let text = capture.stop()
    XCTAssertTrue(text.contains("General discusses Company-wide announcements"),
      "DataSync: the details were not decoded. Captured: \(DocsRedact.redact(text))")
    XCTAssertTrue(text.contains("It keeps messages for 30 days, and is private: false"),
      "DataSync: the retention was not decoded. Captured: \(DocsRedact.redact(text))")
  }

  func test_SetChannel_PlaceholderEtag_RejectedAndUnchanged() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedChannel(
      pubnub,
      id: "general",
      payload: ChannelDetails(name: "General", topic: "Company-wide announcements", retentionDays: 30, isPrivate: false)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.set-channel
    // Replace every mutable field. Every field to keep must be sent back; an omitted field is cleared
    pubnub.dataSync.setChannel(
      id: "general",
      classVersion: 1,
      status: "active",
      payload: ChannelDetails(
        name: "General",
        topic: "All-hands announcements",
        retentionDays: 90,
        isPrivate: false
      ),
      ifMatchesEtag: "3w5e111uk7djz" // Always provide the eTag from the most recent response
    ) { result in
      switch result {
      case let .success(channel):
        print("The set channel: \(channel)")
      case let .failure(error):
        print("Set channel request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitUntil("the sample's request completed") {
      client.recorder.records(named: "Data Sync").count >= baseline + 1
    }
    docsWaitForPrint("the sample's result", in: capture) { $0.contains("Set channel request failed") }
    let text = capture.stop()

    // The placeholder eTag does not match the stored record, so the service answers 412 and keeps the record unchanged.
    let request = client.recorder.records(named: "Data Sync").last
    XCTAssertEqual(request?.statusCode, 412,
      "DataSync: the set did not reach the service as a 412. Recorded: \(client.recorder.summary)")
    XCTAssertTrue(text.contains("If-Match precondition failed"),
      "DataSync: unexpected answer. Captured: \(DocsRedact.redact(text))")
    let stored = docsSettled(
      "DataSync: general is unchanged after the rejected set",
      read: { done in pubnub.dataSync.getChannel(id: "general") { done($0) } },
      accept: { $0.id == "general" }
    )
    let details = try XCTUnwrap(stored?.payload).decode(ChannelDetails.self)
    XCTAssertEqual(details.topic, "Company-wide announcements")
    XCTAssertEqual(details.retentionDays, 30)
  }

  func test_UpdateChannel_PlaceholderEtag_RejectedAndUnchanged() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedChannel(
      pubnub,
      id: "general",
      payload: ChannelDetails(name: "General", topic: "Company-wide announcements", retentionDays: 30, isPrivate: false)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.update-channel
    // Change selected fields, leaving every unaddressed field untouched.
    // The operations are atomic: if any one fails, the channel is left unchanged
    pubnub.dataSync.updateChannel(
      id: "general",
      operations: [
        .replace(path: "/payload/topic", value: "Company announcements"),
        .replace(path: "/payload/retentionDays", value: 365),
        .replace(path: "/payload/isPrivate", value: true),
        .add(path: "/payload/archivedAt", value: "2026-08-11")
      ],
      ifMatchesEtag: "3w5e111uk7djz" // Always provide the eTag from the most recent response
    ) { result in
      switch result {
      case let .success(channel):
        print("The updated channel: \(channel)")
      case let .failure(error):
        print("Update channel request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitUntil("the sample's request completed") {
      client.recorder.records(named: "Data Sync").count >= baseline + 1
    }
    docsWaitForPrint("the sample's result", in: capture) { $0.contains("Update channel request failed") }
    let text = capture.stop()

    // The placeholder eTag does not match the stored record, so the service answers 412 and keeps the record unchanged.
    let request = client.recorder.records(named: "Data Sync").last
    XCTAssertEqual(request?.statusCode, 412,
      "DataSync: the update did not reach the service as a 412. Recorded: \(client.recorder.summary)")
    XCTAssertTrue(text.contains("If-Match precondition failed"),
      "DataSync: unexpected answer. Captured: \(DocsRedact.redact(text))")
    let stored = docsSettled(
      "DataSync: general is unchanged after the rejected update",
      read: { done in pubnub.dataSync.getChannel(id: "general") { done($0) } },
      accept: { $0.id == "general" }
    )
    let details = try XCTUnwrap(stored?.payload).decode(ChannelDetails.self)
    XCTAssertEqual(details.topic, "Company-wide announcements")
    XCTAssertEqual(details.retentionDays, 30)
  }

  func test_RemoveChannel_PlaceholderEtag_RejectedAndUnchanged() throws {
    // Arrange
    let client = try docsClient(.datasync)
    let pubnub = client.pubnub
    seedChannel(
      pubnub,
      id: "general",
      payload: ChannelDetails(name: "General", topic: "Company-wide announcements", retentionDays: 30, isPrivate: false)
    )
    let capture = docsCaptureStdout()
    let baseline = client.recorder.records(named: "Data Sync").count

    // Act
    // snippet.remove-channel
    // Remove a channel
    pubnub.dataSync.removeChannel(
      id: "general",
      ifMatchesEtag: "3w5e111uk7djz" // Always provide the eTag from the most recent response
    ) { result in
      switch result {
      case .success:
        print("The channel was removed")
      case let .failure(error):
        print("Remove channel request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitUntil("the sample's request completed") {
      client.recorder.records(named: "Data Sync").count >= baseline + 1
    }
    docsWaitForPrint("the sample's result", in: capture) { $0.contains("Remove channel request failed") }
    let text = capture.stop()

    // The placeholder eTag does not match the stored record, so the service answers 412 and keeps the record unchanged.
    let request = client.recorder.records(named: "Data Sync").last
    XCTAssertEqual(request?.statusCode, 412,
      "DataSync: the remove did not reach the service as a 412. Recorded: \(client.recorder.summary)")
    XCTAssertTrue(text.contains("If-Match precondition failed"),
      "DataSync: unexpected answer. Captured: \(DocsRedact.redact(text))")
    let stored = docsSettled(
      "DataSync: general still exists after the rejected remove",
      read: { done in pubnub.dataSync.getChannel(id: "general") { done($0) } },
      accept: { $0.id == "general" }
    )
    XCTAssertEqual(stored?.id, "general")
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
}

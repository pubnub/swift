//
//  DocsSnippetJanitorTests.swift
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

/// Removes every resource the docs snippet tests list in `DocsResources`, once per keyset role.
///
/// The `docs_snippets_janitor` lane runs this class before and after a live run. It cleans exactly the listed
/// names. It never lists resources to find what to delete, and never touches DataSync classes or keyset settings.
/// Listing the files of a listed channel is allowed, because the channel itself is listed.
final class DocsSnippetJanitorTests: XCTestCase {
  func test_Janitor_OpenKeyset_RemovesEveryListedResource() throws {
    try removeListedResources(of: .open)
  }

  func test_Janitor_PamKeyset_RemovesEveryListedResource() throws {
    try removeListedResources(of: .pam)
  }

  func test_Janitor_DataSyncKeyset_RemovesEveryListedResource() throws {
    try removeListedResources(of: .datasync)
  }

  private func removeListedResources(of role: DocsRole) throws {
    let resources = DocsResources.all(for: role)
    var tally = JanitorTally()
    defer {
      let summary = "\(tally.calls) calls, \(tally.alreadyClean) already clean, \(tally.failed) failed"
      print("docs-snippets: janitor \(role.rawValue): \(summary)")
    }
    guard !resources.isEmpty else {
      return
    }
    let pubnub = try docsClient(role).pubnub

    removeMessageHistory(resources, pubnub: pubnub, tally: &tally)
    removeFiles(resources, pubnub: pubnub, tally: &tally)
    removeChannelGroups(resources, pubnub: pubnub, tally: &tally)
    removeAppContext(resources, pubnub: pubnub, tally: &tally)
    removePushDevices(resources, pubnub: pubnub, tally: &tally)
    removeDataSync(resources, pubnub: pubnub, tally: &tally)
  }

  /// A wildcard is a subscribe pattern, not a channel or group, so nothing is stored under it. Per-name cleanups skip it.
  private func isWildcardPattern(_ name: String) -> Bool {
    name.contains("*")
  }

  private func removeMessageHistory(_ resources: DocsResourceSet, pubnub: PubNub, tally: inout JanitorTally) {
    for name in resources.channels + resources.channelGroups where isWildcardPattern(name) {
      print("docs-snippets: janitor skipped pattern \(name)")
    }
    for channel in resources.channels where !isWildcardPattern(channel) {
      janitorCall("delete message history of \(channel)", tally: &tally) { done in
        pubnub.deleteMessageHistory(from: channel) { done(janitorOutcome($0)) }
      }
    }
  }

  private func removeFiles(_ resources: DocsResourceSet, pubnub: PubNub, tally: inout JanitorTally) {
    for channel in resources.channels where !isWildcardPattern(channel) {
      var cursor: String?
      repeat {
        let page: (files: [PubNubFile], next: String?)? = janitorCall("list files of \(channel)", tally: &tally) { done in
          pubnub.listFiles(channel: channel, next: cursor) { done(janitorOutcome($0)) }
        }
        for stored in page?.files ?? [] {
          janitorCall("remove file \(stored.fileId) on \(channel)", tally: &tally) { done in
            pubnub.remove(fileId: stored.fileId, filename: stored.filename, channel: channel) { done(janitorOutcome($0)) }
          }
        }
        cursor = page?.next
      } while cursor != nil
    }
  }

  private func removeChannelGroups(_ resources: DocsResourceSet, pubnub: PubNub, tally: inout JanitorTally) {
    for group in resources.channelGroups where !isWildcardPattern(group) {
      janitorCall("delete channel group \(group)", tally: &tally) { done in
        pubnub.remove(channelGroup: group) { done(janitorOutcome($0)) }
      }
    }
  }

  private func removeAppContext(_ resources: DocsResourceSet, pubnub: PubNub, tally: inout JanitorTally) {
    for membership in resources.memberships {
      let metadata = PubNubMembershipMetadataBase(userMetadataId: membership.user, channelMetadataId: membership.channel)
      janitorCall("remove App Context membership of \(membership.user) in \(membership.channel)", tally: &tally) { done in
        pubnub.removeMemberships(userId: membership.user, channels: [metadata]) { done(janitorOutcome($0)) }
      }
    }
    for id in resources.userMetadata {
      janitorCall("remove user metadata \(id)", tally: &tally) { done in
        pubnub.removeUserMetadata(id) { done(janitorOutcome($0)) }
      }
    }
    for id in resources.channelMetadata {
      janitorCall("remove channel metadata \(id)", tally: &tally) { done in
        pubnub.removeChannelMetadata(id) { done(janitorOutcome($0)) }
      }
    }
  }

  private func removePushDevices(_ resources: DocsResourceSet, pubnub: PubNub, tally: inout JanitorTally) {
    for device in resources.pushDevices {
      let label = "remove push registrations of device \(device.token) (\(device.type))"
      guard let token = Data(hexEncodedString: device.token) else {
        tally.failed += 1
        XCTFail("\(label): the device token is not hexadecimal")
        continue
      }
      switch device.type {
      case "apns2":
        guard let topic = device.topic else {
          tally.failed += 1
          XCTFail("\(label): an apns2 device needs a topic")
          continue
        }
        let environment: PubNub.PushEnvironment = device.environment == "production" ? .production : .development
        janitorCall(label, tally: &tally) { done in
          pubnub.removeAllAPNSPushDevice(for: token, on: topic, environment: environment) { done(janitorOutcome($0)) }
        }
      case "apns", "fcm":
        let service: PubNub.PushService = device.type == "apns" ? .apns : .fcm
        janitorCall(label, tally: &tally) { done in
          pubnub.removeAllPushChannelRegistrations(for: token, of: service) { done(janitorOutcome($0)) }
        }
      default:
        tally.failed += 1
        XCTFail("\(label): unknown push type, expected apns, apns2 or fcm")
      }
    }
  }

  private func removeDataSync(_ resources: DocsResourceSet, pubnub: PubNub, tally: inout JanitorTally) {
    for id in resources.dataSyncMemberships {
      janitorCall("remove DataSync membership \(id)", tally: &tally) { done in
        pubnub.dataSync.removeMembership(id: id) { done(janitorOutcome($0)) }
      }
    }
    for id in resources.dataSyncRelationships {
      janitorCall("remove DataSync relationship \(id)", tally: &tally) { done in
        pubnub.dataSync.removeRelationship(id: id) { done(janitorOutcome($0)) }
      }
    }
    for id in resources.dataSyncEntities {
      janitorCall("remove DataSync entity \(id)", tally: &tally) { done in
        pubnub.dataSync.removeEntity(id: id) { done(janitorOutcome($0)) }
      }
    }
    for id in resources.dataSyncUsers {
      janitorCall("remove DataSync user \(id)", tally: &tally) { done in
        pubnub.dataSync.removeUser(id: id) { done(janitorOutcome($0)) }
      }
    }
    for id in resources.dataSyncChannels {
      janitorCall("remove DataSync channel \(id)", tally: &tally) { done in
        pubnub.dataSync.removeChannel(id: id) { done(janitorOutcome($0)) }
      }
    }
  }
}

/// The counts the janitor prints once per role.
private struct JanitorTally {
  /// Every cleanup call made, retries not counted
  var calls = 0
  /// Calls the service answered with 404
  var alreadyClean = 0
  /// Resources whose cleanup failed. Each one has already failed the test with its name.
  var failed = 0
}

/// What one cleanup call returned: a value, or a 404 that means the resource was already gone.
private enum JanitorOutcome<Value> {
  case value(Value)
  case alreadyClean
}

/// Maps a 404 to `alreadyClean` and any other error to a failure that `docsSetUp` reports with the resource name.
private func janitorOutcome<Value>(_ result: Result<Value, Error>) -> Result<JanitorOutcome<Value>, Error> {
  switch result {
  case let .success(value):
    return .success(.value(value))
  case let .failure(error) where DocsRetry.isNotFound(error):
    return .success(.alreadyClean)
  case let .failure(error):
    return .failure(error)
  }
}

private extension DocsResourceSet {
  var isEmpty: Bool {
    channels.isEmpty && channelGroups.isEmpty && userMetadata.isEmpty && channelMetadata.isEmpty
      && memberships.isEmpty && pushDevices.isEmpty
      && dataSyncUsers.isEmpty && dataSyncChannels.isEmpty && dataSyncMemberships.isEmpty
      && dataSyncEntities.isEmpty && dataSyncRelationships.isEmpty
  }
}

extension XCTestCase {
  /// Runs one cleanup call through `docsSetUp`, so transient errors retry and any other error fails the test.
  /// Counts the call in `tally`, and a 404 as already clean. Returns the value, or `nil` when there is none.
  @discardableResult
  fileprivate func janitorCall<Value>(
    _ label: String,
    tally: inout JanitorTally,
    operation: @escaping (@escaping (Result<JanitorOutcome<Value>, Error>) -> Void) -> Void
  ) -> Value? {
    tally.calls += 1
    guard let outcome = docsSetUp(label, operation: operation) else {
      tally.failed += 1
      return nil
    }
    switch outcome {
    case let .value(value):
      return value
    case .alreadyClean:
      tally.alreadyClean += 1
      return nil
    }
  }
}

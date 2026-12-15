//
//  AppContextDocsSnippetTests.swift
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

/// Live tests for the App Context samples of the docs.
///
/// A sample only prints its result. Each test seeds the metadata its sample reads, changes or removes, asserts the
/// request the sample made (recorded by the client the test hands it), and reads the stored state back.
/// App Context reads lag behind writes, so a seeded state is settled before a sample reads it.
final class AppContextDocsSnippetTests: XCTestCase {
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
    let live = try docsLiveCopy(of: pubnub.configuration, role: .open)
    let recorderMark = live.recorder.mark()
    let timetoken = docsSetUp("Time: the live copy of the sample's configuration") { done in
      live.pubnub.time { done($0) }
    }
    XCTAssertNotNil(timetoken)
    docsAssertRecorded("Time", in: live.recorder, since: recorderMark)
  }

  func test_AllUserMetadata_SeededUser_ListsTheUserMetadata() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("App Context: user metadata some-id") { done in
      pubnub.removeUserMetadata("some-id") { done($0) }
    }
    docsSetUp("App Context: set user metadata some-id", retry: .create(recover: { done in
      pubnub.fetchUserMetadata("some-id") { done($0) }
    })) { done in
      pubnub.setUserMetadata(PubNubUserMetadataBase(metadataId: "some-id", name: "Some User")) { done($0) }
    }
    _ = docsSettled("App Context: the user list shows some-id", read: { done in
      pubnub.allUserMetadata { done($0) }
    }, accept: { page in
      page.users.contains { $0.metadataId == "some-id" }
    })
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.all-user-metadata
    // Retrieve all user metadata
    pubnub.allUserMetadata { result in
      switch result {
      case let .success(response):
        print("The user metadata objects: \(response.users)")
        print("The next page used for pagination: \(String(describing: response.next))")
      case let .failure(error):
        print("Fetch All request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The next page used for pagination", in: capture)
    let text = capture.stop()
    docsAssertRecorded("Get All Metadata by UUIDs", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The user metadata objects:"),
      "App Context: no user list printed: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("some-id"),
      "App Context: the user list does not hold some-id: \(DocsRedact.redact(text))"
    )
  }

  func test_FetchUserMetadata_SeededUser_ReturnsTheMetadata() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("App Context: user metadata some-id") { done in
      pubnub.removeUserMetadata("some-id") { done($0) }
    }
    docsSetUp("App Context: set user metadata some-id", retry: .create(recover: { done in
      pubnub.fetchUserMetadata("some-id") { done($0) }
    })) { done in
      pubnub.setUserMetadata(PubNubUserMetadataBase(metadataId: "some-id", name: "Some User")) { done($0) }
    }
    _ = docsSettled("App Context: fetch returns some-id", read: { done in
      pubnub.fetchUserMetadata("some-id") { done($0) }
    }, accept: { metadata in
      metadata.metadataId == "some-id"
    })
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.fetch-user-metadata
    // Retrieve user metadata for a specific identifier
    pubnub.fetchUserMetadata("some-id") { result in
      switch result {
      case let .success(userMetadata):
        print("The metadata for `\(userMetadata.metadataId)`: \(userMetadata)")
      case let .failure(error):
        print("Fetch request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The metadata for", in: capture)
    let text = capture.stop()
    docsAssertRecorded("Fetch Metadata for a UUID", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The metadata for `some-id`:"),
      "App Context: fetch printed no metadata: \(DocsRedact.redact(text))"
    )
  }

  func test_SetUserMetadata_NewUser_StoresNameAndCustomField() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("App Context: user metadata some-id") { done in
      pubnub.removeUserMetadata("some-id") { done($0) }
    }
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.set-user-metadata
    // Set user metadata for a specific identifier
    let userMetadataToSet = PubNubUserMetadataBase(
      metadataId: "some-id",
      name: "Some User",
      custom: ["department": "Engineering"]
    )

    pubnub.setUserMetadata(userMetadataToSet) { result in
      switch result {
      case let .success(userMetadata):
        print("The metadata for `\(userMetadata.metadataId)`: \(userMetadata)")
      case let .failure(error):
        print("Create request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The metadata for", in: capture)
    let text = capture.stop()
    docsAssertRecorded("Set Metadata for a UUID", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The metadata for `some-id`:"),
      "App Context: set printed no metadata: \(DocsRedact.redact(text))"
    )
    _ = docsEventually("App Context: some-id stores the name and the custom field", read: { done in
      pubnub.fetchUserMetadata("some-id") { done($0) }
    }, accept: { metadata in
      metadata.name == "Some User" && metadata.custom?["department"]?.codableValue.stringOptional == "Engineering"
    })
  }

  func test_RemoveUserMetadata_SeededUser_DeletesTheMetadata() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("App Context: user metadata some-id") { done in
      pubnub.removeUserMetadata("some-id") { done($0) }
    }
    docsSetUp("App Context: set user metadata some-id", retry: .create(recover: { done in
      pubnub.fetchUserMetadata("some-id") { done($0) }
    })) { done in
      pubnub.setUserMetadata(PubNubUserMetadataBase(metadataId: "some-id", name: "Some User")) { done($0) }
    }
    _ = docsSettled("App Context: fetch returns some-id", read: { done in
      pubnub.fetchUserMetadata("some-id") { done($0) }
    }, accept: { metadata in
      metadata.metadataId == "some-id"
    })
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.remove-user-metadata
    // Remove user metadata for a specific identifier
    pubnub.removeUserMetadata("some-id") { result in
      switch result {
      case let .success(metadataId):
        print("The metadata has been removed for the identifier `\(metadataId)`")
      case let .failure(error):
        print("Delete request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The metadata has been removed", in: capture)
    let text = capture.stop()
    docsAssertRecorded("Remove Metadata from a UUID", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The metadata has been removed for the identifier `some-id`"),
      "App Context: remove printed no confirmation: \(DocsRedact.redact(text))"
    )
    _ = docsEventually("App Context: some-id is gone", read: { done in
      pubnub.fetchUserMetadata("some-id") { result in
        switch result {
        case .success:
          done(.success(false))
        case let .failure(error):
          done(.success(DocsRetry.isNotFound(error)))
        }
      }
    }, accept: { isGone in
      isGone
    })
  }

  func test_AllChannelMetadata_SeededChannel_ListsTheChannelMetadata() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("App Context: channel metadata some-channel-id") { done in
      pubnub.removeChannelMetadata("some-channel-id") { done($0) }
    }
    docsSetUp("App Context: set channel metadata some-channel-id", retry: .create(recover: { done in
      pubnub.fetchChannelMetadata("some-channel-id") { done($0) }
    })) { done in
      pubnub.setChannelMetadata(PubNubChannelMetadataBase(metadataId: "some-channel-id", name: "Channel Name")) { done($0) }
    }
    _ = docsSettled("App Context: the channel list shows some-channel-id", read: { done in
      pubnub.allChannelMetadata { done($0) }
    }, accept: { page in
      page.channels.contains { $0.metadataId == "some-channel-id" }
    })
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.all-channel-metadata
    // Retrieve all channel metadata
    pubnub.allChannelMetadata { result in
      switch result {
      case let .success(response):
        print("The channel metadata objects \(response.channels)")
        print("The next page used for pagination: \(String(describing: response.next))")
      case let .failure(error):
        print("Fetch All request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The next page used for pagination", in: capture)
    let text = capture.stop()
    docsAssertRecorded("Get All Metadata for Channels", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The channel metadata objects"),
      "App Context: no channel list printed: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("some-channel-id"),
      "App Context: the channel list does not hold some-channel-id: \(DocsRedact.redact(text))"
    )
  }

  func test_FetchChannelMetadata_SeededChannel_ReturnsTheMetadata() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("App Context: channel metadata some-channel-id") { done in
      pubnub.removeChannelMetadata("some-channel-id") { done($0) }
    }
    docsSetUp("App Context: set channel metadata some-channel-id", retry: .create(recover: { done in
      pubnub.fetchChannelMetadata("some-channel-id") { done($0) }
    })) { done in
      pubnub.setChannelMetadata(PubNubChannelMetadataBase(metadataId: "some-channel-id", name: "Channel Name")) { done($0) }
    }
    _ = docsSettled("App Context: fetch returns some-channel-id", read: { done in
      pubnub.fetchChannelMetadata("some-channel-id") { done($0) }
    }, accept: { metadata in
      metadata.metadataId == "some-channel-id"
    })
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.fetch-channel-metadata
    // Retrieve channel metadata for a specific identifier
    pubnub.fetchChannelMetadata("some-channel-id") { result in
      switch result {
      case let .success(channelMetadata):
        print("The metadata for `\(channelMetadata.metadataId)`: \(channelMetadata)")
      case let .failure(error):
        print("Fetch request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The metadata for", in: capture)
    let text = capture.stop()
    docsAssertRecorded("Fetch Metadata for a Channel", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The metadata for `some-channel-id`:"),
      "App Context: fetch printed no metadata: \(DocsRedact.redact(text))"
    )
  }

  func test_SetChannelMetadata_NewChannel_StoresTheName() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("App Context: channel metadata some-channel-id") { done in
      pubnub.removeChannelMetadata("some-channel-id") { done($0) }
    }
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.set-channel-metadata
    // Set channel metadata for a specific identifier
    let channelMetadataToSet = PubNubChannelMetadataBase(
      metadataId: "some-channel-id",
      name: "Channel Name"
    )

    pubnub.setChannelMetadata(channelMetadataToSet) { result in
      switch result {
      case let .success(channelMetadata):
        print("The metadata for `\(channelMetadata.metadataId)`: \(channelMetadata)")
      case let .failure(error):
        print("Create request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The metadata for", in: capture)
    let text = capture.stop()
    docsAssertRecorded("Set Metadata for a Channel", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The metadata for `some-channel-id`:"),
      "App Context: set printed no metadata: \(DocsRedact.redact(text))"
    )
    _ = docsEventually("App Context: some-channel-id stores the name", read: { done in
      pubnub.fetchChannelMetadata("some-channel-id") { done($0) }
    }, accept: { metadata in
      metadata.name == "Channel Name"
    })
  }

  func test_UpdateExistingChannelMetadata_ChangedFields_StoresNameAndCustomField() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("App Context: channel metadata yourChannelMetadataId") { done in
      pubnub.removeChannelMetadata("yourChannelMetadataId") { done($0) }
    }
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.update-existing-channel-metadata
    // Simulates a reference to already fetched channel metadata
    var existingChannelMetadata = PubNubChannelMetadataBase(
      metadataId: "yourChannelMetadataId",
      name: "Offtopic",
      type: "Miscellaneous",
      status: "active",
      custom: ["admin": "John Stones"]
    )

    // Modify properties directly, such as updating `custom` and `name`
    existingChannelMetadata.custom = ["admin": "Charles Dawson"]
    existingChannelMetadata.name = "Unrelated"

    // When you're ready, set the updated metadata on the server to persist the changes:
    pubnub.setChannelMetadata(existingChannelMetadata) { result in
      switch result {
      case let .success(metadata):
        print("Did successfully set channel metadata with \(metadata.metadataId)")
      case let .failure(error):
        print("Unexpected error along the way: \(error)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "Did successfully set channel metadata", in: capture)
    let text = capture.stop()
    docsAssertRecorded("Set Metadata for a Channel", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("Did successfully set channel metadata with yourChannelMetadataId"),
      "App Context: update printed no confirmation: \(DocsRedact.redact(text))"
    )
    _ = docsEventually("App Context: yourChannelMetadataId stores the changed fields", read: { done in
      pubnub.fetchChannelMetadata("yourChannelMetadataId") { done($0) }
    }, accept: { metadata in
      metadata.name == "Unrelated" && metadata.custom?["admin"]?.codableValue.stringOptional == "Charles Dawson"
    })
  }

  func test_RemoveChannelMetadata_SeededChannel_DeletesTheMetadata() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("App Context: channel metadata some-channel-id") { done in
      pubnub.removeChannelMetadata("some-channel-id") { done($0) }
    }
    docsSetUp("App Context: set channel metadata some-channel-id", retry: .create(recover: { done in
      pubnub.fetchChannelMetadata("some-channel-id") { done($0) }
    })) { done in
      pubnub.setChannelMetadata(PubNubChannelMetadataBase(metadataId: "some-channel-id", name: "Channel Name")) { done($0) }
    }
    _ = docsSettled("App Context: fetch returns some-channel-id", read: { done in
      pubnub.fetchChannelMetadata("some-channel-id") { done($0) }
    }, accept: { metadata in
      metadata.metadataId == "some-channel-id"
    })
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.remove-channel-metadata
    // Remove channel metadata for a specific identifier
    pubnub.removeChannelMetadata("some-channel-id") { result in
      switch result {
      case let .success(metadataId):
        print("The metadata has been removed for the channel `\(metadataId)`")
      case let .failure(error):
        print("Delete request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The metadata has been removed", in: capture)
    let text = capture.stop()
    docsAssertRecorded("Remove Metadata from a Channel", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The metadata has been removed for the channel `some-channel-id`"),
      "App Context: remove printed no confirmation: \(DocsRedact.redact(text))"
    )
    _ = docsEventually("App Context: some-channel-id is gone", read: { done in
      pubnub.fetchChannelMetadata("some-channel-id") { result in
        switch result {
        case .success:
          done(.success(false))
        case let .failure(error):
          done(.success(DocsRetry.isNotFound(error)))
        }
      }
    }, accept: { isGone in
      isGone
    })
  }

  func test_FetchMemberships_SeededMembership_ListsTheChannelMembership() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("App Context: user metadata some-user-id") { done in
      pubnub.removeUserMetadata("some-user-id") { done($0) }
    }
    docsCleanUpAfterTest("App Context: channel metadata my_channel") { done in
      pubnub.removeChannelMetadata("my_channel") { done($0) }
    }
    docsCleanUpAfterTest("App Context: membership of some-user-id in my_channel") { done in
      pubnub.removeMemberships(
        userId: "some-user-id",
        channels: [PubNubMembershipMetadataBase(userMetadataId: "some-user-id", channelMetadataId: "my_channel")]
      ) { done($0) }
    }
    docsSetUp("App Context: set user metadata some-user-id", retry: .create(recover: { done in
      pubnub.fetchUserMetadata("some-user-id") { done($0) }
    })) { done in
      pubnub.setUserMetadata(PubNubUserMetadataBase(metadataId: "some-user-id")) { done($0) }
    }
    docsSetUp("App Context: set channel metadata my_channel", retry: .create(recover: { done in
      pubnub.fetchChannelMetadata("my_channel") { done($0) }
    })) { done in
      pubnub.setChannelMetadata(PubNubChannelMetadataBase(metadataId: "my_channel", name: "My Channel")) { done($0) }
    }
    docsSetUp("App Context: set membership of some-user-id in my_channel", retry: .create(recover: { done in
      pubnub.fetchMemberships(userId: "some-user-id") { done($0) }
    })) { done in
      pubnub.setMemberships(
        userId: "some-user-id",
        channels: [PubNubMembershipMetadataBase(userMetadataId: "some-user-id", channelMetadataId: "my_channel")]
      ) { done($0) }
    }
    _ = docsSettled("App Context: the membership list shows my_channel", read: { done in
      pubnub.fetchMemberships(userId: "some-user-id") { done($0) }
    }, accept: { page in
      page.memberships.contains { $0.channelMetadataId == "my_channel" }
    })
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.fetch-memberships
    // Retrieve channel memberships for a specific user identifier
    pubnub.fetchMemberships(userId: "some-user-id") { result in
      switch result {
      case let .success(response):
        print("The channel memberships for the userId: \(response.memberships)")
        print("The next page used for pagination: \(String(describing: response.next))")
      case let .failure(error):
        print("Fetch Memberships request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The next page used for pagination", in: capture)
    let text = capture.stop()
    docsAssertRecorded("Fetch the Membership Metadata for a UUID", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The channel memberships for the userId:"),
      "App Context: fetch printed no membership list: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("my_channel"),
      "App Context: the membership list does not hold my_channel: \(DocsRedact.redact(text))"
    )
  }

  func test_FetchMembershipsSort_SeededMemberships_SortsByChannelName() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("App Context: user metadata someUserId") { done in
      pubnub.removeUserMetadata("someUserId") { done($0) }
    }
    docsCleanUpAfterTest("App Context: channel metadata my_channel") { done in
      pubnub.removeChannelMetadata("my_channel") { done($0) }
    }
    docsCleanUpAfterTest("App Context: channel metadata my_channel_2") { done in
      pubnub.removeChannelMetadata("my_channel_2") { done($0) }
    }
    docsCleanUpAfterTest("App Context: memberships of someUserId") { done in
      pubnub.removeMemberships(
        userId: "someUserId",
        channels: [
          PubNubMembershipMetadataBase(userMetadataId: "someUserId", channelMetadataId: "my_channel"),
          PubNubMembershipMetadataBase(userMetadataId: "someUserId", channelMetadataId: "my_channel_2")
        ]
      ) { done($0) }
    }
    docsSetUp("App Context: set user metadata someUserId", retry: .create(recover: { done in
      pubnub.fetchUserMetadata("someUserId") { done($0) }
    })) { done in
      pubnub.setUserMetadata(PubNubUserMetadataBase(metadataId: "someUserId")) { done($0) }
    }
    docsSetUp("App Context: set channel metadata my_channel", retry: .create(recover: { done in
      pubnub.fetchChannelMetadata("my_channel") { done($0) }
    })) { done in
      pubnub.setChannelMetadata(PubNubChannelMetadataBase(metadataId: "my_channel", name: "Zulu")) { done($0) }
    }
    docsSetUp("App Context: set channel metadata my_channel_2", retry: .create(recover: { done in
      pubnub.fetchChannelMetadata("my_channel_2") { done($0) }
    })) { done in
      pubnub.setChannelMetadata(PubNubChannelMetadataBase(metadataId: "my_channel_2", name: "Alpha")) { done($0) }
    }
    docsSetUp("App Context: set memberships of someUserId", retry: .create(recover: { done in
      pubnub.fetchMemberships(userId: "someUserId") { done($0) }
    })) { done in
      pubnub.setMemberships(
        userId: "someUserId",
        channels: [
          PubNubMembershipMetadataBase(userMetadataId: "someUserId", channelMetadataId: "my_channel"),
          PubNubMembershipMetadataBase(userMetadataId: "someUserId", channelMetadataId: "my_channel_2")
        ]
      ) { done($0) }
    }
    _ = docsSettled("App Context: the sorted memberships list both channels", read: { done in
      pubnub.fetchMemberships(userId: "someUserId", sort: [.init(property: .object(.name))]) { done($0) }
    }, accept: { page in
      page.memberships.map { $0.channelMetadataId } == ["my_channel_2", "my_channel"]
    })
    let capture = docsCaptureStdout()
    let before = client.recorder.records(named: "Fetch the Membership Metadata for a UUID").count

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.fetch-memberships-sort
    // Retrieve channel memberships for a specific user identifier and sort them by name
    pubnub.fetchMemberships(
      userId: "someUserId",
      sort: [.init(property: .object(.name))]
    ) { result in
      switch result {
      case let .success(response):
        print("List of channel memberships: \(response.memberships)")
        print("The next page used for pagination: \(String(describing: response.next))")
      case let .failure(error):
        print("An error occurred: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The next page used for pagination", in: capture)
    let text = capture.stop()
    docsAssertRecorded("Fetch the Membership Metadata for a UUID", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("List of channel memberships:"),
      "App Context: sorted fetch printed no list: \(DocsRedact.redact(text))"
    )
    _ = docsEventually("App Context: the sorted list orders my_channel_2 before my_channel", read: { done in
      pubnub.fetchMemberships(userId: "someUserId", sort: [.init(property: .object(.name))]) { done($0) }
    }, accept: { page in
      page.memberships.map { $0.channelMetadataId } == ["my_channel_2", "my_channel"]
    })
  }

  func test_SetMemberships_NewMembership_StoresTheChannelMembership() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("App Context: user metadata my_user") { done in
      pubnub.removeUserMetadata("my_user") { done($0) }
    }
    docsCleanUpAfterTest("App Context: channel metadata my_channel") { done in
      pubnub.removeChannelMetadata("my_channel") { done($0) }
    }
    docsCleanUpAfterTest("App Context: membership of my_user in my_channel") { done in
      pubnub.removeMemberships(
        userId: "my_user",
        channels: [PubNubMembershipMetadataBase(userMetadataId: "my_user", channelMetadataId: "my_channel")]
      ) { done($0) }
    }
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.set-memberships
    let membershipToSet = PubNubMembershipMetadataBase(
      userMetadataId: "my_user",
      channelMetadataId: "my_channel"
    )

    // Set channel memberships for a specific user identifier
    pubnub.setMemberships(
      userId: membershipToSet.userMetadataId,
      channels: [membershipToSet]
    ) { result in
      switch result {
      case let .success(response):
        print("The channel memberships for the userId: \(response.memberships)")
        print("The next page used for pagination: \(String(describing: response.next))")
      case let .failure(error):
        print("Update Memberships request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The next page used for pagination", in: capture)
    let text = capture.stop()
    docsAssertRecorded("Set the Membership Metadata for a UUID", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The channel memberships for the userId:"),
      "App Context: set printed no membership list: \(DocsRedact.redact(text))"
    )
    _ = docsEventually("App Context: my_user holds the membership in my_channel", read: { done in
      pubnub.fetchMemberships(userId: "my_user") { done($0) }
    }, accept: { page in
      page.memberships.contains { $0.channelMetadataId == "my_channel" }
    })
  }

  func test_RemoveMemberships_SeededMembership_DeletesTheChannelMembership() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("App Context: user metadata my_user") { done in
      pubnub.removeUserMetadata("my_user") { done($0) }
    }
    docsCleanUpAfterTest("App Context: channel metadata my_channel") { done in
      pubnub.removeChannelMetadata("my_channel") { done($0) }
    }
    docsCleanUpAfterTest("App Context: membership of my_user in my_channel") { done in
      pubnub.removeMemberships(
        userId: "my_user",
        channels: [PubNubMembershipMetadataBase(userMetadataId: "my_user", channelMetadataId: "my_channel")]
      ) { done($0) }
    }
    docsSetUp("App Context: set user metadata my_user", retry: .create(recover: { done in
      pubnub.fetchUserMetadata("my_user") { done($0) }
    })) { done in
      pubnub.setUserMetadata(PubNubUserMetadataBase(metadataId: "my_user")) { done($0) }
    }
    docsSetUp("App Context: set channel metadata my_channel", retry: .create(recover: { done in
      pubnub.fetchChannelMetadata("my_channel") { done($0) }
    })) { done in
      pubnub.setChannelMetadata(PubNubChannelMetadataBase(metadataId: "my_channel", name: "My Channel")) { done($0) }
    }
    docsSetUp("App Context: set membership of my_user in my_channel", retry: .create(recover: { done in
      pubnub.fetchMemberships(userId: "my_user") { done($0) }
    })) { done in
      pubnub.setMemberships(
        userId: "my_user",
        channels: [PubNubMembershipMetadataBase(userMetadataId: "my_user", channelMetadataId: "my_channel")]
      ) { done($0) }
    }
    _ = docsSettled("App Context: my_user holds the membership in my_channel", read: { done in
      pubnub.fetchMemberships(userId: "my_user") { done($0) }
    }, accept: { page in
      page.memberships.contains { $0.channelMetadataId == "my_channel" }
    })
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.remove-memberships
    let membershipToRemove = PubNubMembershipMetadataBase(
      userMetadataId: "my_user",
      channelMetadataId: "my_channel"
    )

    // Remove channel memberships for a specific user identifier
    pubnub.removeMemberships(
      userId: membershipToRemove.userMetadataId,
      channels: [membershipToRemove]
    ) { result in
      switch result {
      case let .success(response):
        print("The channel memberships for the userId: \(response.memberships)")
        print("The next page used for pagination: \(String(describing: response.next))")
      case let .failure(error):
        print("Update Memberships request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The next page used for pagination", in: capture)
    let text = capture.stop()
    docsAssertRecorded("Set the Membership Metadata for a UUID", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The channel memberships for the userId:"),
      "App Context: remove printed no membership list: \(DocsRedact.redact(text))"
    )
    _ = docsEventually("App Context: my_user no longer holds my_channel", read: { done in
      pubnub.fetchMemberships(userId: "my_user") { done($0) }
    }, accept: { page in
      !page.memberships.contains { $0.channelMetadataId == "my_channel" }
    })
  }

  func test_FetchMembers_SeededMember_ListsTheChannelMember() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("App Context: user metadata my_user") { done in
      pubnub.removeUserMetadata("my_user") { done($0) }
    }
    docsCleanUpAfterTest("App Context: channel metadata my_channel_id") { done in
      pubnub.removeChannelMetadata("my_channel_id") { done($0) }
    }
    docsCleanUpAfterTest("App Context: membership of my_user in my_channel_id") { done in
      pubnub.removeMemberships(
        userId: "my_user",
        channels: [PubNubMembershipMetadataBase(userMetadataId: "my_user", channelMetadataId: "my_channel_id")]
      ) { done($0) }
    }
    docsSetUp("App Context: set user metadata my_user", retry: .create(recover: { done in
      pubnub.fetchUserMetadata("my_user") { done($0) }
    })) { done in
      pubnub.setUserMetadata(PubNubUserMetadataBase(metadataId: "my_user")) { done($0) }
    }
    docsSetUp("App Context: set channel metadata my_channel_id", retry: .create(recover: { done in
      pubnub.fetchChannelMetadata("my_channel_id") { done($0) }
    })) { done in
      pubnub.setChannelMetadata(PubNubChannelMetadataBase(metadataId: "my_channel_id", name: "My Channel")) { done($0) }
    }
    docsSetUp("App Context: set membership of my_user in my_channel_id", retry: .create(recover: { done in
      pubnub.fetchMemberships(userId: "my_user") { done($0) }
    })) { done in
      pubnub.setMemberships(
        userId: "my_user",
        channels: [PubNubMembershipMetadataBase(userMetadataId: "my_user", channelMetadataId: "my_channel_id")]
      ) { done($0) }
    }
    _ = docsSettled("App Context: my_channel_id lists my_user as a member", read: { done in
      pubnub.fetchMembers(channel: "my_channel_id") { done($0) }
    }, accept: { page in
      page.memberships.contains { $0.userMetadataId == "my_user" }
    })
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.fetch-members
    // Retrieve members for a specific channel
    pubnub.fetchMembers(channel: "my_channel_id") { result in
      switch result {
      case let .success(response):
        print("The user members for the channel: \(response.memberships)")
        print("The next page used for pagination: \(String(describing: response.next))")
      case let .failure(error):
        print("Fetch Memberships request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The next page used for pagination", in: capture)
    let text = capture.stop()
    docsAssertRecorded("Fetch the Membership Metadata of a Channel", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The user members for the channel:"),
      "App Context: fetch printed no member list: \(DocsRedact.redact(text))"
    )
    XCTAssertTrue(
      text.contains("my_user"),
      "App Context: the member list does not hold my_user: \(DocsRedact.redact(text))"
    )
  }

  func test_SetMembers_NewMember_StoresTheChannelMember() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("App Context: user metadata my_user") { done in
      pubnub.removeUserMetadata("my_user") { done($0) }
    }
    docsCleanUpAfterTest("App Context: channel metadata my_channel") { done in
      pubnub.removeChannelMetadata("my_channel") { done($0) }
    }
    docsCleanUpAfterTest("App Context: membership of my_user in my_channel") { done in
      pubnub.removeMemberships(
        userId: "my_user",
        channels: [PubNubMembershipMetadataBase(userMetadataId: "my_user", channelMetadataId: "my_channel")]
      ) { done($0) }
    }
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.set-members
    let userToSet = PubNubMembershipMetadataBase(
      userMetadataId: "my_user",
      channelMetadataId: "my_channel"
    )

    // Set members for a specific channel
    pubnub.setMembers(
      channel: userToSet.channelMetadataId,
      users: [userToSet]
    ) { result in
      switch result {
      case let .success(response):
        print("The user members for the channel: \(response.memberships)")
        print("The next page used for pagination: \(String(describing: response.next))")
      case let .failure(error):
        print("Update Memberships request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The next page used for pagination", in: capture)
    let text = capture.stop()
    docsAssertRecorded("Set the Membership Metadata of a Channel", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The user members for the channel:"),
      "App Context: set printed no member list: \(DocsRedact.redact(text))"
    )
    _ = docsEventually("App Context: my_channel lists my_user as a member", read: { done in
      pubnub.fetchMembers(channel: "my_channel") { done($0) }
    }, accept: { page in
      page.memberships.contains { $0.userMetadataId == "my_user" }
    })
  }

  func test_RemoveMembers_SeededMember_DeletesTheChannelMember() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    docsCleanUpAfterTest("App Context: user metadata my_user") { done in
      pubnub.removeUserMetadata("my_user") { done($0) }
    }
    docsCleanUpAfterTest("App Context: channel metadata my_channel") { done in
      pubnub.removeChannelMetadata("my_channel") { done($0) }
    }
    docsCleanUpAfterTest("App Context: membership of my_user in my_channel") { done in
      pubnub.removeMemberships(
        userId: "my_user",
        channels: [PubNubMembershipMetadataBase(userMetadataId: "my_user", channelMetadataId: "my_channel")]
      ) { done($0) }
    }
    docsSetUp("App Context: set user metadata my_user", retry: .create(recover: { done in
      pubnub.fetchUserMetadata("my_user") { done($0) }
    })) { done in
      pubnub.setUserMetadata(PubNubUserMetadataBase(metadataId: "my_user")) { done($0) }
    }
    docsSetUp("App Context: set channel metadata my_channel", retry: .create(recover: { done in
      pubnub.fetchChannelMetadata("my_channel") { done($0) }
    })) { done in
      pubnub.setChannelMetadata(PubNubChannelMetadataBase(metadataId: "my_channel", name: "My Channel")) { done($0) }
    }
    docsSetUp("App Context: set member my_user of my_channel", retry: .create(recover: { done in
      pubnub.fetchMembers(channel: "my_channel") { done($0) }
    })) { done in
      pubnub.setMembers(
        channel: "my_channel",
        users: [PubNubMembershipMetadataBase(userMetadataId: "my_user", channelMetadataId: "my_channel")]
      ) { done($0) }
    }
    _ = docsSettled("App Context: my_channel lists my_user as a member", read: { done in
      pubnub.fetchMembers(channel: "my_channel") { done($0) }
    }, accept: { page in
      page.memberships.contains { $0.userMetadataId == "my_user" }
    })
    let capture = docsCaptureStdout()

    // Act
    let recorderMark = client.recorder.mark()
    // snippet.remove-members
    let memberToRemove = PubNubMembershipMetadataBase(
      userMetadataId: "my_user",
      channelMetadataId: "my_channel"
    )

    // Remove members for a specific channel
    pubnub.removeMembers(
      channel: memberToRemove.channelMetadataId,
      users: [memberToRemove]
    ) { result in
      switch result {
      case let .success(response):
        print("The user members of the channel: \(response.memberships)")
        print("The next page used for pagination: \(String(describing: response.next))")
      case let .failure(error):
        print("Update Memberships request failed with error: \(error.localizedDescription)")
      }
    }
    // snippet.end

    // Assert
    docsWaitForPrint(containing: "The next page used for pagination", in: capture)
    let text = capture.stop()
    docsAssertRecorded("Set the Membership Metadata of a Channel", in: client.recorder, since: recorderMark)
    XCTAssertTrue(
      text.contains("The user members of the channel:"),
      "App Context: remove printed no member list: \(DocsRedact.redact(text))"
    )
    _ = docsEventually("App Context: my_channel no longer lists my_user", read: { done in
      pubnub.fetchMembers(channel: "my_channel") { done($0) }
    }, accept: { page in
      !page.memberships.contains { $0.userMetadataId == "my_user" }
    })
  }
}

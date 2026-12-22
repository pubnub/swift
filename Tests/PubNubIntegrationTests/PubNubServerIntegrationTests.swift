//
//  PubNubServerIntegrationTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import XCTest
import PubNubSDK
import PubNubServerSDK

final class PubNubServerIntegrationTests: XCTestCase {
  func test_Publish_FromServerClientOnSignatureEnforcingKeyset_ReturnsTimetoken() throws {
    let publishExpect = XCTestExpectation(description: "Publish response")
    let server = makeServer()
    let channel = randomString()

    defer {
      waitForCompletion {
        server.pubnub.deleteMessageHistory(from: channel, completion: $0)
      }
    }

    server.pubnub.publish(channel: channel, message: "signed publish") { result in
      switch result {
      case let .success(timetoken):
        XCTAssertGreaterThan(timetoken, 0)
      case let .failure(error):
        XCTFail("Unexpected error: \(error)")
      }
      publishExpect.fulfill()
    }

    wait(for: [publishExpect], timeout: 10.0)
  }

  func test_DataSyncSetUser_FromServerClientOnSignatureEnforcingKeyset_ReturnsReplacedUser() throws {
    let setUserExpect = XCTestExpectation(description: "Set User response")
    let server = makeServer()
    let userId = randomString()

    defer {
      waitForCompletion {
        server.pubnub.dataSync.removeUser(id: userId, completion: $0)
      }
    }

    server.pubnub.dataSync.setUser(
      id: userId,
      classVersion: 1,
      status: "active",
      payload: ["fullName": "Signed PUT User", "email": "signed.put@example.com"]
    ) { result in
      switch result {
      case let .success(user):
        XCTAssertEqual(user.id, userId)
        XCTAssertEqual(user.status, "active")
      case let .failure(error):
        XCTFail("Unexpected error: \(error)")
      }
      setUserExpect.fulfill()
    }

    wait(for: [setUserExpect], timeout: 10.0)
  }

  func test_CompressedPublish_FromServerClientOnSignatureEnforcingKeyset_ReturnsTimetoken() throws {
    let publishExpect = XCTestExpectation(description: "Compressed publish response")
    let server = makeServer()
    let channel = randomString()

    defer {
      waitForCompletion {
        server.pubnub.deleteMessageHistory(from: channel, completion: $0)
      }
    }

    server.pubnub.publish(channel: channel, message: ["text": "signed compressed publish"], shouldCompress: true) { result in
      switch result {
      case let .success(timetoken):
        XCTAssertGreaterThan(timetoken, 0)
      case let .failure(error):
        XCTFail("Unexpected error: \(error)")
      }
      publishExpect.fulfill()
    }

    wait(for: [publishExpect], timeout: 10.0)
  }

  func test_Publish_FromServerClientWithAllLogLevels_NeverLogsSecretKey() throws {
    let publishExpect = XCTestExpectation(description: "Publish response")
    let credentials = makeCredentials()
    let logWriter = MockLogWriter()
    let server = makeServer(credentials: credentials, logWriter: logWriter)
    let channel = randomString()

    defer {
      waitForCompletion {
        server.pubnub.deleteMessageHistory(from: channel, completion: $0)
      }
    }

    server.pubnub.publish(channel: channel, message: "signed publish") { result in
      switch result {
      case .success:
        break
      case let .failure(error):
        XCTFail("Unexpected error: \(error)")
      }
      publishExpect.fulfill()
    }

    wait(for: [publishExpect], timeout: 10.0)

    XCTAssertFalse(logWriter.messages.isEmpty)
    XCTAssertFalse(logWriter.messages.contains { $0.contains(credentials.secretKey) })
  }

  func test_Subscribe_FromServerClientOnSignatureEnforcingKeyset_ReceivesPublishedMessage() throws {
    let publishExpect = XCTestExpectation(description: "Publish response")
    let messageExpect = XCTestExpectation(description: "Message received")
    let server = makeServer()
    let channel = randomString()

    defer {
      server.pubnub.unsubscribeAll()
      waitForCompletion {
        server.pubnub.deleteMessageHistory(from: channel, completion: $0)
      }
    }

    server.pubnub.onMessage = { message in
      XCTAssertEqual(message.channel, channel)
      XCTAssertEqual(message.payload.stringOptional, "signed subscribe")
      messageExpect.fulfill()
    }
    server.pubnub.subscribeSynchronously(to: [channel])
    server.pubnub.publish(channel: channel, message: "signed subscribe") { result in
      switch result {
      case .success:
        break
      case let .failure(error):
        XCTFail("Unexpected error: \(error)")
      }
      publishExpect.fulfill()
    }

    wait(for: [publishExpect, messageExpect], timeout: 10.0)
  }

  func test_Subscribe_FromServerClientOnSignatureEnforcingKeyset_HeartbeatSucceeds() throws {
    let heartbeatExpect = XCTestExpectation(description: "Heartbeat response")
    let logWriter = ExpectorNetworkResponseLogWriter { response in
      guard response.url.contains("/heartbeat") else {
        return
      }
      XCTAssertEqual(response.status, 200)
      heartbeatExpect.fulfill()
    }
    let server = makeServer(logWriter: logWriter)
    let channel = randomString()

    defer { server.pubnub.unsubscribeAll() }

    server.pubnub.subscribe(to: [channel])

    wait(for: [heartbeatExpect], timeout: 10.0)
  }

  func test_Unsubscribe_FromServerClientOnSignatureEnforcingKeyset_LeaveSucceeds() throws {
    let leaveExpect = XCTestExpectation(description: "Leave response")
    let logWriter = ExpectorNetworkResponseLogWriter { response in
      guard response.url.contains("/leave") else {
        return
      }
      XCTAssertEqual(response.status, 200)
      leaveExpect.fulfill()
    }
    let server = makeServer(logWriter: logWriter)
    let channel = randomString()
    server.pubnub.subscribeSynchronously(to: [channel])

    server.pubnub.unsubscribe(from: [channel])

    wait(for: [leaveExpect], timeout: 10.0)
  }

  func test_DownloadFile_FromServerClientOnSignatureEnforcingKeyset_ReturnsUploadedContents() throws {
    let downloadExpect = XCTestExpectation(description: "Download response")
    let server = makeServer()
    server.pubnub.fileURLSession = URLSession(configuration: .default, delegate: FileSessionManager(), delegateQueue: .main)
    let channel = randomString()
    let localFileURL = FileManager.default.temporaryDirectory.appendingPathComponent(randomString())
    var uploadedFile: PubNubFile?

    defer {
      if let uploadedFile {
        waitForCompletion {
          server.pubnub.remove(fileId: uploadedFile.fileId, filename: uploadedFile.filename, channel: channel, completion: $0)
        }
      }
      waitForCompletion {
        server.pubnub.deleteMessageHistory(from: channel, completion: $0)
      }
      try? FileManager.default.removeItem(at: localFileURL)
    }

    server.pubnub.send(
      .data(Data("signed download".utf8), contentType: "text/plain"),
      channel: channel,
      remoteFilename: "signed-download.txt"
    ) { sendResult in
      switch sendResult {
      case let .success(sendResponse):
        uploadedFile = sendResponse.file
        server.pubnub.download(file: sendResponse.file, toFileURL: localFileURL) { downloadResult in
          switch downloadResult {
          case let .success(downloadResponse):
            do {
              XCTAssertEqual(try String(contentsOf: downloadResponse.file.fileURL, encoding: .utf8), "signed download")
            } catch {
              XCTFail("Unexpected error reading the downloaded file: \(error)")
            }
          case let .failure(error):
            XCTFail("Unexpected error: \(error)")
          }
          downloadExpect.fulfill()
        }
      case let .failure(error):
        XCTFail("Unexpected upload error: \(error)")
        downloadExpect.fulfill()
      }
    }

    wait(for: [downloadExpect], timeout: 30.0)
  }

  func test_GrantToken_WithChannelsGroupsAndUserIds_ParsesBackWithSamePermissions() throws {
    let grantExpect = XCTestExpectation(description: "Grant Token response")
    let server = makeServer()
    let authorizedUserId = randomString()
    let channel = randomString()
    let channelGroup = randomString()
    let userId = randomString()
    let channelPattern = "^\(randomString())-.*"
    var grantedToken: String?

    defer {
      if let grantedToken {
        waitForCompletion {
          server.revokeToken(grantedToken, completion: $0)
        }
      }
    }

    server.grantToken(
      ttl: 15,
      authorizedUserId: authorizedUserId,
      resources: PubNubServer.TokenResources(
        channels: [channel: [.read, .write, .join]],
        groups: [channelGroup: [.read, .manage]],
        uuids: [userId: [.get, .update, .delete]]
      ),
      patterns: PubNubServer.TokenResources(channels: [channelPattern: .read]),
      meta: ["role": "moderator", "level": 3]
    ) { result in
      switch result {
      case let .success(token):
        grantedToken = token
        let parsed = server.pubnub.parse(token: token)
        XCTAssertEqual(parsed?.ttl, 15)
        XCTAssertEqual(parsed?.authorizedUUID, authorizedUserId)
        XCTAssertEqual(parsed?.meta, ["role": "moderator", "level": 3])
        XCTAssertEqual(parsed?.resources.channels, [channel: [.read, .write, .join]])
        XCTAssertEqual(parsed?.resources.groups, [channelGroup: [.read, .manage]])
        XCTAssertEqual(parsed?.resources.uuids, [userId: [.get, .update, .delete]])
        XCTAssertEqual(parsed?.patterns.channels, [channelPattern: .read])
        XCTAssertEqual(parsed?.patterns.groups, [:])
        XCTAssertEqual(parsed?.patterns.uuids, [:])
      case let .failure(error):
        XCTFail("Unexpected error: \(error)")
      }
      grantExpect.fulfill()
    }

    wait(for: [grantExpect], timeout: 10.0)
  }

  func test_RevokeToken_WithGrantedToken_CompletesSuccessfully() throws {
    let revokeExpect = XCTestExpectation(description: "Revoke Token response")
    let server = makeServer()
    let channel = randomString()

    server.grantToken(ttl: 15, resources: PubNubServer.TokenResources(channels: [channel: .read])) { grantResult in
      switch grantResult {
      case let .success(token):
        server.revokeToken(token) { revokeResult in
          switch revokeResult {
          case .success:
            break
          case let .failure(error):
            XCTFail("Unexpected error: \(error)")
          }
          revokeExpect.fulfill()
        }
      case let .failure(error):
        XCTFail("Unexpected grant error: \(error)")
        revokeExpect.fulfill()
      }
    }

    wait(for: [revokeExpect], timeout: 10.0)
  }

  func test_GrantToken_WithDataSyncResourcesAndPatterns_ParsesBackWithSameDataSyncPermissions() throws {
    let grantExpect = XCTestExpectation(description: "Grant Token response")
    let server = makeServer()
    let entityId = randomString()
    let relationshipId = randomString()
    let membershipId = randomString()
    let entityPattern = "^\(randomString())-.*"
    var grantedToken: String?

    defer {
      if let grantedToken {
        waitForCompletion {
          server.revokeToken(grantedToken, completion: $0)
        }
      }
    }

    server.grantToken(
      ttl: 15,
      resources: PubNubServer.TokenResources(
        dataSyncEntities: [entityId: [.get, .update]],
        dataSyncRelationships: [relationshipId: [.get, .create, .delete]],
        dataSyncMemberships: [membershipId: [.get, .create, .update, .delete]]
      ),
      patterns: PubNubServer.TokenResources(dataSyncEntities: [entityPattern: .get])
    ) { result in
      switch result {
      case let .success(token):
        grantedToken = token
        let parsed = server.pubnub.parse(token: token)
        XCTAssertEqual(parsed?.resources.dataSyncEntities, [entityId: [.get, .update]])
        XCTAssertEqual(parsed?.resources.dataSyncRelationships, [relationshipId: [.get, .create, .delete]])
        XCTAssertEqual(parsed?.resources.dataSyncMemberships, [membershipId: [.get, .create, .update, .delete]])
        XCTAssertEqual(parsed?.patterns.dataSyncEntities, [entityPattern: .get])
        XCTAssertEqual(parsed?.patterns.dataSyncRelationships, [:])
        XCTAssertEqual(parsed?.patterns.dataSyncMemberships, [:])
      case let .failure(error):
        XCTFail("Unexpected error: \(error)")
      }
      grantExpect.fulfill()
    }

    wait(for: [grantExpect], timeout: 10.0)
  }
}

// MARK: - Helpers

private extension PubNubServerIntegrationTests {
  func makeCredentials() -> DataSyncTestCredentials {
    DataSyncTestCredentials(bundle: Bundle(for: PubNubServerIntegrationTests.self))
  }

  /// A server client with a fresh User ID and no Auth Key or Token, so only the Signature authorizes its requests
  ///
  /// - Parameter logWriter: Receives the client's log messages at every level, when set
  func makeServer(credentials: DataSyncTestCredentials? = nil, logWriter: LogWriter? = nil) -> PubNubServer {
    let credentials = credentials ?? makeCredentials()
    let configuration = PubNubConfiguration(
      publishKey: credentials.publishKey,
      subscribeKey: credentials.subscribeKey,
      userId: randomString(),
      origin: credentials.origin
    )

    return PubNubServer(
      configuration: configuration,
      secretKey: credentials.secretKey,
      logger: logWriter.map { PubNubLogger(levels: .all, writers: [$0]) } ?? PubNubLogger.defaultLogger()
    )
  }
}

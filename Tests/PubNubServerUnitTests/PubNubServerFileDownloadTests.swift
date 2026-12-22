//
//  PubNubServerFileDownloadTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import XCTest
import PubNubSDK
@testable import PubNubServerSDK

final class PubNubServerFileDownloadTests: XCTestCase {
  func test_GenerateFileDownloadURL_FromServerClient_ReturnsURLSignedWithSecretKey() throws {
    let server = PubNubServer(
      configuration: PubNubConfiguration(publishKey: "pub-c-key", subscribeKey: "sub-c-key", userId: "user"),
      secretKey: "sec-c-test-only-not-a-real-key"
    )

    let url = try server.pubnub.generateFileDownloadURL(channel: "channel", fileId: "file-id", filename: "name.txt")

    // The `timestamp` is the client's clock, so the expected URL is the unsigned URL signed at that `timestamp`
    var components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
    let queryItems = try XCTUnwrap(components.percentEncodedQueryItems)
    let timestamp = try XCTUnwrap(Int(try XCTUnwrap(queryItems.first { $0.name == "timestamp" }?.value)))
    components.percentEncodedQueryItems = queryItems.filter { !["timestamp", "signature"].contains($0.name) }
    let unsignedRequest = URLRequest(url: try XCTUnwrap(components.url))
    let expectedRequest = try RequestSigner(publishKey: "pub-c-key", secretKey: "sec-c-test-only-not-a-real-key")
      .signed(unsignedRequest, timestamp: timestamp)
    XCTAssertEqual(components.percentEncodedPath, "/v1/files/sub-c-key/channels/channel/files/file-id/name.txt")
    XCTAssertEqual(url, expectedRequest.url)
  }

  func test_FileURLSession_OfServerClient_StartsTransfersWithoutSystemScheduling() {
    let server = PubNubServer(
      configuration: PubNubConfiguration(publishKey: "pub-c-key", subscribeKey: "sub-c-key", userId: "user"),
      secretKey: "sec-c-test-only-not-a-real-key"
    )

    let sessionConfiguration = server.pubnub.fileURLSession.configuration

    // Only a background session has an identifier, and the system can delay its transfers past the Signature window
    XCTAssertNil(sessionConfiguration.identifier)
    XCTAssertFalse(sessionConfiguration.isDiscretionary)
  }
}

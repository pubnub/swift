//
//  GrantTokenRouterTests.swift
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

final class GrantTokenRouterTests: XCTestCase {
  private let configuration = PubNubConfiguration(
    publishKey: "pub-key",
    subscribeKey: "sub-key",
    userId: "server-user"
  )

  func test_GrantToken_WithChannelResources_BuildsPostToGrantPath() throws {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["room-1": [.read, .write]]),
      secretKeyExists: true,
      configuration: configuration
    )

    let request = try router.asURLRequest.get()

    XCTAssertEqual(request.httpMethod, "POST")
    XCTAssertEqual(request.url?.path, "/v3/pam/sub-key/grant")
    XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json; charset=UTF-8")
  }

  func test_GrantToken_WithChannelResources_EncodesBodyWithEmptyMapsAndMeta() throws {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["room-1": [.read, .write]]),
      secretKeyExists: true,
      configuration: configuration
    )

    let body = try bodyString(of: router)

    XCTAssertEqual(
      body,
      #"{"permissions":{"meta":{},"patterns":{"channels":{},"#
        + #""datasync:entities":{},"datasync:memberships":{},"datasync:relationships":{},"groups":{},"uuids":{}},"#
        + #""resources":{"channels":{"room-1":3},"#
        + #""datasync:entities":{},"datasync:memberships":{},"datasync:relationships":{},"#
        + #""groups":{},"uuids":{}}},"ttl":60}"#
    )
  }

  func test_GrantToken_WithClientAuthToken_SendsDefaultQueryItemsWithoutAuth() throws {
    var configuration = configuration
    configuration.authToken = "client-token"
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["room-1": .read]),
      secretKeyExists: true,
      configuration: configuration
    )

    let queryItems = try router.queryItems.get()

    XCTAssertEqual(queryItems.map(\.name), ["pnsdk", "uuid"])
    XCTAssertEqual(queryItems.first { $0.name == "uuid" }?.value, "server-user")
    XCTAssertTrue(try XCTUnwrap(queryItems.first { $0.name == "pnsdk" }?.value).hasPrefix("PubNubSwift-"))
  }

  func test_GrantToken_WithPatternsOnly_EncodesPatternsAndEmptyResources() throws {
    let router = GrantTokenRouter(
      ttl: 15,
      patterns: PubNubServer.TokenResources(
        channels: ["room-.*": [.read, .join]],
        groups: ["cg-.*": [.read, .manage]],
        uuids: ["user-.*": [.get, .update, .delete]]
      ),
      secretKeyExists: true,
      configuration: configuration
    )

    let body = try bodyString(of: router)

    XCTAssertEqual(
      body,
      #"{"permissions":{"meta":{},"patterns":{"channels":{"room-.*":129},"#
        + #""datasync:entities":{},"datasync:memberships":{},"datasync:relationships":{},"#
        + #""groups":{"cg-.*":5},"uuids":{"user-.*":104}},"#
        + #""resources":{"channels":{},"#
        + #""datasync:entities":{},"datasync:memberships":{},"datasync:relationships":{},"#
        + #""groups":{},"uuids":{}}},"ttl":15}"#
    )
  }

  func test_GrantToken_WithResourcesAndPatterns_EncodesBoth() throws {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(
        channels: ["room-1": .read, "room-2": [.write, .delete]],
        uuids: ["alice": .get]
      ),
      patterns: PubNubServer.TokenResources(groups: ["cg-.*": .read]),
      secretKeyExists: true,
      configuration: configuration
    )

    let body = try bodyString(of: router)

    XCTAssertEqual(
      body,
      #"{"permissions":{"meta":{},"patterns":{"channels":{},"#
        + #""datasync:entities":{},"datasync:memberships":{},"datasync:relationships":{},"#
        + #""groups":{"cg-.*":1},"uuids":{}},"#
        + #""resources":{"channels":{"room-1":1,"room-2":10},"#
        + #""datasync:entities":{},"datasync:memberships":{},"datasync:relationships":{},"#
        + #""groups":{},"uuids":{"alice":32}}},"ttl":60}"#
    )
  }

  func test_GrantToken_WithAuthorizedUserId_EncodesUuidInPermissions() throws {
    let router = GrantTokenRouter(
      ttl: 60,
      authorizedUserId: "alice",
      resources: PubNubServer.TokenResources(channels: ["room-1": .read]),
      secretKeyExists: true,
      configuration: configuration
    )

    let body = try bodyString(of: router)

    XCTAssertEqual(
      body,
      #"{"permissions":{"meta":{},"patterns":{"channels":{},"#
        + #""datasync:entities":{},"datasync:memberships":{},"datasync:relationships":{},"groups":{},"uuids":{}},"#
        + #""resources":{"channels":{"room-1":1},"#
        + #""datasync:entities":{},"datasync:memberships":{},"datasync:relationships":{},"#
        + #""groups":{},"uuids":{}},"uuid":"alice"},"ttl":60}"#
    )
  }

  func test_GrantToken_WithScalarMeta_EncodesMetaInPermissions() throws {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["room-1": .read]),
      meta: ["role": "admin", "level": 3, "ratio": 0.5, "active": true],
      secretKeyExists: true,
      configuration: configuration
    )

    let body = try bodyString(of: router)

    XCTAssertEqual(
      body,
      #"{"permissions":{"meta":{"active":true,"level":3,"ratio":0.5,"role":"admin"},"#
        + #""patterns":{"channels":{},"#
        + #""datasync:entities":{},"datasync:memberships":{},"datasync:relationships":{},"groups":{},"uuids":{}},"#
        + #""resources":{"channels":{"room-1":1},"#
        + #""datasync:entities":{},"datasync:memberships":{},"datasync:relationships":{},"#
        + #""groups":{},"uuids":{}}},"ttl":60}"#
    )
  }

  func test_GrantToken_WithDataSyncResources_EncodesDataSyncKeys() throws {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(
        dataSyncEntities: ["vehicle.corolla": [.get, .update]],
        dataSyncRelationships: ["assignment.alice": [.get, .create]],
        dataSyncMemberships: ["membership-1": [.get, .create, .update, .delete]]
      ),
      secretKeyExists: true,
      configuration: configuration
    )

    let body = try bodyString(of: router)

    XCTAssertEqual(
      body,
      #"{"permissions":{"meta":{},"patterns":{"channels":{},"datasync:entities":{},"datasync:memberships":{},"#
        + #""datasync:relationships":{},"groups":{},"uuids":{}},"#
        + #""resources":{"channels":{},"datasync:entities":{"vehicle.corolla":96},"#
        + #""datasync:memberships":{"membership-1":120},"datasync:relationships":{"assignment.alice":48},"#
        + #""groups":{},"uuids":{}}},"ttl":60}"#
    )
  }

  func test_GrantToken_WithDataSyncPatterns_EncodesDataSyncPatternKeys() throws {
    let router = GrantTokenRouter(
      ttl: 60,
      patterns: PubNubServer.TokenResources(
        dataSyncEntities: ["^vehicle\\..*": .get],
        dataSyncRelationships: ["^assignment\\..*": .delete],
        dataSyncMemberships: ["^member-.*": .update]
      ),
      secretKeyExists: true,
      configuration: configuration
    )

    let body = try bodyString(of: router)

    XCTAssertEqual(
      body,
      #"{"permissions":{"meta":{},"patterns":{"channels":{},"datasync:entities":{"^vehicle\\..*":32},"#
        + #""datasync:memberships":{"^member-.*":64},"datasync:relationships":{"^assignment\\..*":8},"#
        + #""groups":{},"uuids":{}},"#
        + #""resources":{"channels":{},"datasync:entities":{},"datasync:memberships":{},"#
        + #""datasync:relationships":{},"groups":{},"uuids":{}}},"ttl":60}"#
    )
  }
}

// MARK: - Validation

extension GrantTokenRouterTests {
  func test_GrantToken_WithNoResourcesOrPatterns_FailsWithMissingRequiredParameter() {
    let router = GrantTokenRouter(ttl: 60, secretKeyExists: true, configuration: configuration)

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .missingRequiredParameter)
    XCTAssertEqual(error?.details, ["Grant Token requires at least one resource or pattern"])
  }

  func test_GrantToken_WithOnlyEmptyPermissionMaps_FailsWithMissingRequiredParameter() {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: [:], groups: [:], uuids: [:]),
      patterns: PubNubServer.TokenResources(),
      secretKeyExists: true,
      configuration: configuration
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .missingRequiredParameter)
  }

  func test_GrantToken_WithEmptyGrant_FailsToBuildRequest() {
    let router = GrantTokenRouter(ttl: 60, secretKeyExists: true, configuration: configuration)

    let result = router.asURLRequest

    XCTAssertThrowsError(try result.get()) { error in
      XCTAssertEqual(error.pubNubError?.reason, .missingRequiredParameter)
    }
  }

  func test_GrantToken_WithMissingSubscribeKey_FailsWithMissingSubscribeKey() {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["room-1": .read]),
      secretKeyExists: true,
      configuration: PubNubConfiguration(publishKey: "pub-key", subscribeKey: "", userId: "server-user")
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .missingSubscribeKey)
  }

  func test_GrantToken_WithMissingPublishKey_FailsWithMissingPublishKey() {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["room-1": .read]),
      secretKeyExists: true,
      configuration: PubNubConfiguration(publishKey: nil, subscribeKey: "sub-key", userId: "server-user")
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .missingPublishKey)
  }

  func test_GrantToken_WithMissingPublishAndSubscribeKeys_FailsWithMissingPublishAndSubscribeKey() {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["room-1": .read]),
      secretKeyExists: true,
      configuration: PubNubConfiguration(publishKey: "", subscribeKey: "", userId: "server-user")
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .missingPublishAndSubscribeKey)
  }

  func test_GrantToken_WithMissingPublishKeyAndEmptyGrant_FailsWithMissingPublishKey() {
    let router = GrantTokenRouter(
      ttl: 60,
      secretKeyExists: true,
      configuration: PubNubConfiguration(publishKey: nil, subscribeKey: "sub-key", userId: "server-user")
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .missingPublishKey)
  }

  func test_GrantToken_WithoutSecretKey_FailsWithMissingRequiredParameter() {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["room-1": .read]),
      secretKeyExists: false,
      configuration: configuration
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .missingRequiredParameter)
    XCTAssertEqual(error?.details, ["Missing Secret Key"])
  }

  func test_GrantToken_WithoutSecretKeyAndWithEmptyGrant_FailsWithMissingSecretKey() {
    let router = GrantTokenRouter(ttl: 60, secretKeyExists: false, configuration: configuration)

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .missingRequiredParameter)
    XCTAssertEqual(error?.details, ["Missing Secret Key"])
  }

  func test_GrantToken_WithoutSecretKeyAndWithMissingPublishKey_FailsWithMissingPublishKey() {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["room-1": .read]),
      secretKeyExists: false,
      configuration: PubNubConfiguration(publishKey: nil, subscribeKey: "sub-key", userId: "server-user")
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .missingPublishKey)
  }

  func test_GrantToken_WithEveryChannelPermission_PassesValidation() {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(
        channels: ["room-1": [.read, .write, .manage, .delete, .create, .get, .update, .join]]
      ),
      secretKeyExists: true,
      configuration: configuration
    )

    let error = router.validationError

    XCTAssertNil(error)
  }

  func test_GrantToken_WithAllowedChannelGroupAndUserIdPermissions_PassesValidation() {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(
        groups: ["cg-1": [.read, .manage]],
        uuids: ["alice": [.get, .update, .delete]]
      ),
      secretKeyExists: true,
      configuration: configuration
    )

    let error = router.validationError

    XCTAssertNil(error)
  }

  func test_GrantToken_WithAllowedDataSyncPermissionsOnly_PassesValidation() {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(dataSyncEntities: ["vehicle.corolla": [.get, .create, .update, .delete]]),
      patterns: PubNubServer.TokenResources(
        dataSyncRelationships: ["^assignment\\..*": [.get, .create, .update, .delete]],
        dataSyncMemberships: ["^member-.*": [.get, .create, .update, .delete]]
      ),
      secretKeyExists: true,
      configuration: configuration
    )

    let error = router.validationError

    XCTAssertNil(error)
  }

  func test_GrantToken_WithReadOnDataSyncEntityResource_FailsWithInvalidArguments() {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(dataSyncEntities: ["vehicle.corolla": [.get, .read]]),
      secretKeyExists: true,
      configuration: configuration
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .invalidArguments)
    XCTAssertEqual(
      error?.details,
      ["DataSync entity resource 'vehicle.corolla' has permissions not allowed on DataSync entities: read. "
        + "Allowed: delete, create, get, update"]
    )
  }

  func test_GrantToken_WithJoinOnDataSyncRelationshipPattern_FailsWithInvalidArguments() {
    let router = GrantTokenRouter(
      ttl: 60,
      patterns: PubNubServer.TokenResources(dataSyncRelationships: ["^assignment\\..*": [.join, .manage]]),
      secretKeyExists: true,
      configuration: configuration
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .invalidArguments)
    XCTAssertEqual(
      error?.details,
      [#"DataSync relationship pattern '^assignment\..*' has permissions not allowed on DataSync relationships: "#
        + "manage, join. Allowed: delete, create, get, update"]
    )
  }

  func test_GrantToken_WithDataSyncAllOnDataSyncMembershipResource_FailsWithInvalidArguments() {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(dataSyncMemberships: ["membership-1": .dataSyncAll]),
      secretKeyExists: true,
      configuration: configuration
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .invalidArguments)
    XCTAssertEqual(
      error?.details,
      ["DataSync membership resource 'membership-1' has permissions not allowed on DataSync memberships: "
        + "read, write, manage, join. Allowed: delete, create, get, update"]
    )
  }

  func test_GrantToken_WithUnknownChannelPermissionBit_FailsWithInvalidArguments() {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(channels: ["room-1": PAMPermission(rawValue: 256)]),
      secretKeyExists: true,
      configuration: configuration
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .invalidArguments)
    XCTAssertEqual(
      error?.details,
      ["Channel resource 'room-1' has permissions not allowed on channels: unknown (raw value 256). "
        + "Allowed: read, write, manage, delete, create, get, update, join"]
    )
  }

  func test_GrantToken_WithJoinOnChannelGroupResource_FailsWithInvalidArguments() {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(groups: ["cg-1": [.read, .join]]),
      secretKeyExists: true,
      configuration: configuration
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .invalidArguments)
    XCTAssertEqual(
      error?.details,
      ["Channel group resource 'cg-1' has permissions not allowed on channel groups: join. Allowed: read, manage"]
    )
  }

  func test_GrantToken_WithWriteOnChannelGroupPattern_FailsWithInvalidArguments() {
    let router = GrantTokenRouter(
      ttl: 60,
      patterns: PubNubServer.TokenResources(groups: ["cg-.*": [.write, .delete]]),
      secretKeyExists: true,
      configuration: configuration
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .invalidArguments)
    XCTAssertEqual(
      error?.details,
      ["Channel group pattern 'cg-.*' has permissions not allowed on channel groups: write, delete. "
        + "Allowed: read, manage"]
    )
  }

  func test_GrantToken_WithReadOnUserIdResource_FailsWithInvalidArguments() {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(uuids: ["alice": [.get, .read]]),
      secretKeyExists: true,
      configuration: configuration
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .invalidArguments)
    XCTAssertEqual(
      error?.details,
      ["User ID resource 'alice' has permissions not allowed on User IDs: read. Allowed: delete, get, update"]
    )
  }

  func test_GrantToken_WithJoinOnUserIdPattern_FailsWithInvalidArguments() {
    let router = GrantTokenRouter(
      ttl: 60,
      patterns: PubNubServer.TokenResources(uuids: ["user-.*": .join]),
      secretKeyExists: true,
      configuration: configuration
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .invalidArguments)
    XCTAssertEqual(
      error?.details,
      ["User ID pattern 'user-.*' has permissions not allowed on User IDs: join. Allowed: delete, get, update"]
    )
  }

  func test_GrantToken_WithSeveralInvalidEntries_ReportsEachInOrder() {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(groups: ["cg-b": .write, "cg-a": .join], uuids: ["alice": .read]),
      patterns: PubNubServer.TokenResources(groups: ["cg-.*": .get]),
      secretKeyExists: true,
      configuration: configuration
    )

    let error = router.validationError?.pubNubError

    XCTAssertEqual(error?.reason, .invalidArguments)
    XCTAssertEqual(
      error?.details,
      [
        "Channel group resource 'cg-a' has permissions not allowed on channel groups: join. Allowed: read, manage",
        "Channel group resource 'cg-b' has permissions not allowed on channel groups: write. Allowed: read, manage",
        "User ID resource 'alice' has permissions not allowed on User IDs: read. Allowed: delete, get, update",
        "Channel group pattern 'cg-.*' has permissions not allowed on channel groups: get. Allowed: read, manage"
      ]
    )
  }

  func test_GrantToken_WithInvalidPermission_FailsToBuildRequest() {
    let router = GrantTokenRouter(
      ttl: 60,
      resources: PubNubServer.TokenResources(groups: ["cg-1": .join]),
      secretKeyExists: true,
      configuration: configuration
    )

    let result = router.asURLRequest

    XCTAssertThrowsError(try result.get()) { error in
      XCTAssertEqual(error.pubNubError?.reason, .invalidArguments)
    }
  }
}

// MARK: - Helpers

private extension GrantTokenRouterTests {
  func bodyString(of router: GrantTokenRouter) throws -> String {
    let body = try XCTUnwrap(router.body.get())
    return try XCTUnwrap(String(data: body, encoding: .utf8))
  }
}

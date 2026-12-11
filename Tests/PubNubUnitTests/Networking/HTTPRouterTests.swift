//
//  HTTPRouterTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import XCTest
@testable import PubNubSDK

final class HTTPRouterTests: XCTestCase {
  let config = TestPubNubFactory.makeConfig(subscribeKey: "demo-sub")

  func test_AsURLRequest_PreservesSuppliedContentType() throws {
    let suppliedContentType = "application/vnd.example+json"
    let router = BodyRouter(configuration: config, additionalHeaders: [Constant.contentTypeHeaderKey: suppliedContentType])

    let request = try router.asURLRequest.get()

    XCTAssertEqual(request.value(forHTTPHeaderField: Constant.contentTypeHeaderKey), suppliedContentType)
    XCTAssertNotEqual(request.value(forHTTPHeaderField: Constant.contentTypeHeaderKey), Constant.defaultContentTypeHeader)
  }

  func test_AsURLRequest_AppliesDefaultContentType() throws {
    let suppliedContentType = "application/vnd.example+json"
    let router = BodyRouter(configuration: config)
    let request = try router.asURLRequest.get()

    XCTAssertEqual(request.value(forHTTPHeaderField: Constant.contentTypeHeaderKey), Constant.defaultContentTypeHeader)
    XCTAssertNotEqual(request.value(forHTTPHeaderField: Constant.contentTypeHeaderKey), suppliedContentType)
  }

  func test_AsURLRequest_ForNonGetMethods_IgnoresLocalCacheData() throws {
    let methods: [HTTPMethod] = [.post, .put, .patch, .delete]

    let requests = try methods.map { try BodyRouter(configuration: config, method: $0).asURLRequest.get() }

    XCTAssertEqual(
      requests.map(\.cachePolicy),
      [.reloadIgnoringLocalCacheData, .reloadIgnoringLocalCacheData, .reloadIgnoringLocalCacheData, .reloadIgnoringLocalCacheData]
    )
  }

  func test_AsURLRequest_ForGetMethod_UsesProtocolCachePolicy() throws {
    let router = BodyRouter(configuration: config, method: .get)

    let request = try router.asURLRequest.get()

    XCTAssertEqual(request.cachePolicy, .useProtocolCachePolicy)
  }
}

private struct BodyRouter: HTTPRouter {
  let configuration: RouterConfiguration
  let additionalHeaders: [String: String]
  let method: HTTPMethod

  init(configuration: RouterConfiguration, additionalHeaders: [String: String] = [:], method: HTTPMethod = .post) {
    self.configuration = configuration
    self.additionalHeaders = additionalHeaders
    self.method = method
  }

  var service: PubNubService { .unknown }
  var category: String { "HTTPRouter" }
  var path: Result<String, Error> { .success("/test") }
  var queryItems: Result<[URLQueryItem], Error> { .success(defaultQueryItems) }
  var body: Result<Data?, Error> { .success(Data("{}".utf8)) }
  var keysRequired: PNKeyRequirement { .none }
  var pamVersion: PAMVersionRequirement { .none }
}

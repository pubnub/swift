//
//  URL+PubNubTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import XCTest
@testable import PubNubSDK

final class URLPubNubTests: XCTestCase {
  func test_AppendingQueryItems_WithExistingQuery_AppendsNewItem() throws {
    let testString = "https://example.com?one=two&key=value"
    let url = try XCTUnwrap(URL(string: "https://example.com?one=two"))
    let queryItem = URLQueryItem(name: "key", value: "value")

    let newURL = url.appendingQueryItems([queryItem])

    XCTAssertEqual(newURL?.absoluteString, testString)
  }

  func test_AppendingQueryItems_WithNoExistingQuery_CreatesQueryString() throws {
    let testString = "https://example.com?key=value"
    let url = try XCTUnwrap(URL(string: "https://example.com"))
    let queryItem = URLQueryItem(name: "key", value: "value")

    let newURL = url.appendingQueryItems([queryItem])

    XCTAssertEqual(newURL?.absoluteString, testString)
  }

  func test_AppendingQueryItems_WithEncodedPlusAndQuestionMarkInQuery_KeepsThemEncoded() throws {
    let url = try XCTUnwrap(URL(string: "https://example.com?filter-expr=a%2Bb%3Fc&uuid=x%20y"))
    let queryItem = URLQueryItem(name: "instanceid", value: "abc")

    let newURL = url.appendingQueryItems([queryItem])

    XCTAssertEqual(newURL?.absoluteString, "https://example.com?filter-expr=a%2Bb%3Fc&uuid=x%20y&instanceid=abc")
  }

  func test_AppendingQueryItems_WithPlusAndQuestionMarkInNewValue_PercentEncodesThem() throws {
    let url = try XCTUnwrap(URL(string: "https://example.com?one=two"))
    let queryItem = URLQueryItem(name: "key", value: "a+b?c d")

    let newURL = url.appendingQueryItems([queryItem])

    XCTAssertEqual(newURL?.absoluteString, "https://example.com?one=two&key=a%2Bb%3Fc%20d")
  }

  func test_AppendingQueryItems_WithExistingName_ReplacesItsValueInPlace() throws {
    let url = try XCTUnwrap(URL(string: "https://example.com?key=old&filter-expr=a%2Bb"))
    let queryItem = URLQueryItem(name: "key", value: "new")

    let newURL = url.appendingQueryItems([queryItem])

    XCTAssertEqual(newURL?.absoluteString, "https://example.com?key=new&filter-expr=a%2Bb")
  }

  func test_AppendingQueryItems_WithExistingNameEncodedDifferently_ReplacesItInPlace() throws {
    let url = try XCTUnwrap(URL(string: "https://example.com?user%2Did=old&one=two"))
    let queryItem = URLQueryItem(name: "user-id", value: "new")

    let newURL = url.appendingQueryItems([queryItem])

    XCTAssertEqual(newURL?.absoluteString, "https://example.com?user-id=new&one=two")
  }

  func test_AppendingQueryItems_WithExistingNameContainingUnencodedPlus_ReplacesItInPlace() throws {
    let url = try XCTUnwrap(URL(string: "https://example.com?a+b=old&one=two"))
    let queryItem = URLQueryItem(name: "a+b", value: "new")

    let newURL = url.appendingQueryItems([queryItem])

    XCTAssertEqual(newURL?.absoluteString, "https://example.com?a%2Bb=new&one=two")
  }
}

//
//  ImportTestResource.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import XCTest
@testable import PubNubSDK

enum ImportTestResourceError: Error, LocalizedError {
  case jsonResourceNotFound
  case resourceDataConversionFailure
  case malformedMockResource

  var errorDescription: String? {
    switch self {
    case .jsonResourceNotFound:
      return "JSON Resource was not found at URL"
    case .resourceDataConversionFailure:
      return "Contents of URL could not be transformed into Data"
    case .malformedMockResource:
      return "MockResource was malformed, and not useable"
    }
  }
}

struct EndpointResource: Codable {
  var code: Int
  var body: AnyJSON?
}

struct URLErrorResource: Codable {
  var rawURLErrorCode: Int
}

extension URLErrorResource {
  var urlError: URLError {
    return URLError(URLError.Code(rawValue: rawURLErrorCode))
  }
}

enum ImportTestResource {
  // PubNub.xcodeproj copies the fixtures into the test bundle itself, but SwiftPM emits them
  // into a separate resource bundle that only `Bundle.module` resolves. Package.swift defines
  // `PUBNUB_SPM_TESTS` to tell the two apart. Toolchain flags cannot: `Xcode` is also set by
  // `swift test` when SwiftPM uses the Swift Build engine (the default in Swift 6.4).
  #if PUBNUB_SPM_TESTS
  static let testsBundle = Bundle.module
  #else
  static let testsBundle = Bundle(for: PubNubConfigurationTests.self)
  #endif

  static func importResource(_ filename: String, withExtension ext: String = "json") throws -> Data {
    let url = try ImportTestResource.resourceURL(filename, withExtension: ext)

    guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else {
      throw ImportTestResourceError.resourceDataConversionFailure
    }

    return data
  }

  static func resourceURL(_ filename: String, withExtension ext: String = "json") throws -> URL {
    guard let url = testsBundle.url(forResource: filename, withExtension: ext) else {
      throw ImportTestResourceError.jsonResourceNotFound
    }

    return url
  }

  static func testResource<T>(_ filename: String) -> T? where T: Decodable {
    do {
      let data = try importResource(filename)
      return try? JSONDecoder().decode(T.self, from: data)
    } catch {
      XCTFail("Failed to import requested resource file \(filename).json due to \(error.localizedDescription)")
      return nil
    }
  }
}

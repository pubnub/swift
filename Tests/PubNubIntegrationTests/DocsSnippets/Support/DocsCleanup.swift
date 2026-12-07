//
//  DocsCleanup.swift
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

/// Classifies errors for retries outside the markers (R3). A sample itself is never retried (R2).
enum DocsRetry {
  /// 5xx, 429, timeouts and lost connections are transient. 4xx and assertion failures never are.
  static func isTransient(_ error: Error) -> Bool {
    guard let reason = error.pubNubError?.reason else {
      return (error as? URLError) != nil
    }
    switch reason {
    case .tooManyRequests, .internalServiceError, .serviceUnavailable, .unrecognizedStatusCode,
         .timedOut, .nameResolutionFailure, .connectionFailure, .connectionOverDataFailure, .connectionLost,
         .badServerResponse, .unknown:
      // `unrecognizedStatusCode` covers 502 and 504, which have no case of their own.
      return true
    default:
      return false
    }
  }

  static func isNotFound(_ error: Error) -> Bool {
    error.pubNubError?.reason == .resourceNotFound
  }
}

extension XCTestCase {
  /// Runs a setup operation, retrying transient failures up to `attempts` times. Fails the test on any other error.
  /// Only for arrange and cleanup code outside the markers.
  @discardableResult
  func docsSetUp<T>(
    _ label: String,
    attempts: Int = 4,
    timeout: TimeInterval = 15,
    file: StaticString = #filePath,
    line: UInt = #line,
    operation: @escaping (@escaping (Result<T, Error>) -> Void) -> Void
  ) -> T? {
    var lastError: Error?
    for attempt in 1...attempts {
      var outcome: Result<T, Error>?
      let done = XCTestExpectation(description: "\(label), attempt \(attempt)")
      operation { result in
        outcome = result
        done.fulfill()
      }
      guard XCTWaiter().wait(for: [done], timeout: timeout) == .completed, let outcome else {
        lastError = URLError(.timedOut)
        continue
      }
      switch outcome {
      case let .success(value):
        return value
      case let .failure(error) where DocsRetry.isTransient(error) && attempt < attempts:
        let redacted = DocsRedact.redact(String(describing: error))
        print("docs-snippets: \(label) attempt \(attempt) failed transiently, retrying: \(redacted)")
        lastError = error
        docsPause(Double(attempt))
      case let .failure(error):
        XCTFail("\(label) failed: \(DocsRedact.redact(String(describing: error)))", file: file, line: line)
        return nil
      }
    }
    let lastRedacted = DocsRedact.redact(String(describing: lastError))
    XCTFail("\(label) failed after \(attempts) attempts: \(lastRedacted)", file: file, line: line)
    return nil
  }

  /// Registers a cleanup that runs when the test ends, whatever the outcome, newest first and before clients stop.
  /// A 404 is silent. Any other failure prints one line and never fails the test (F4).
  func docsCleanUpAfterTest<T>(
    _ label: String,
    operation: @escaping (@escaping (Result<T, Error>) -> Void) -> Void
  ) {
    addTeardownBlock {
      var outcome: Result<T, Error>?
      let done = XCTestExpectation(description: "cleanup \(label)")
      operation { result in
        outcome = result
        done.fulfill()
      }
      guard XCTWaiter().wait(for: [done], timeout: 15) == .completed else {
        print("docs-snippets: cleanup \(label) timed out")
        return
      }
      if case let .failure(error) = outcome, !DocsRetry.isNotFound(error) {
        print("docs-snippets: cleanup \(label) failed: \(DocsRedact.redact(String(describing: error)))")
      }
    }
  }
}

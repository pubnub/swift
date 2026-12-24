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

/// Classifies errors for retries outside the sample regions. A sample itself is never retried.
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

/// How `docsSetUp` repeats a failed attempt. The policy depends on whether repeating the call can run it twice.
enum DocsSetUpRetry<Value> {
  /// Retries 5xx, 429, timeouts and lost connections. For reads and deletes, which repeat safely.
  case transient
  /// Retries like `.transient`. On attempt 2 or later, a 409 conflict means an earlier attempt already created the
  /// object, so `recover` reads it back and that read is the setup's result.
  case create(recover: (@escaping (Result<Value, Error>) -> Void) -> Void)
  /// Retries only 429, which the server answers before it runs the request. Any other failure fails the setup at once,
  /// so a publish, a send or a create never runs twice.
  case nonIdempotent

  /// Whether this policy repeats the call after `error`.
  func retries(after error: Error) -> Bool {
    switch self {
    case .transient, .create:
      return DocsRetry.isTransient(error)
    case .nonIdempotent:
      return error.pubNubError?.reason == .tooManyRequests
    }
  }
}

extension XCTestCase {
  /// Runs a setup operation, repeating failed attempts up to `attempts` times as `retry` allows. Fails the test otherwise.
  /// Only for arrange and cleanup code outside the markers.
  ///
  /// `timeout` is per attempt and must be above the SDK request timeout (60 s for `URLSessionConfiguration.default`),
  /// so a slow answer from the SDK arrives before the wait gives up and a retry starts.
  @discardableResult
  func docsSetUp<T>(
    _ label: String,
    attempts: Int = 4,
    timeout: TimeInterval = 70,
    retry: DocsSetUpRetry<T> = .transient,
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
        if case .nonIdempotent = retry {
          // No answer does not mean the call did not run, so it is not repeated.
          XCTFail("\(label) got no answer within \(timeout)s, and it is not repeated", file: file, line: line)
          return nil
        }
        lastError = URLError(.timedOut)
        continue
      }
      switch outcome {
      case let .success(value):
        return value
      case let .failure(error) where attempt > 1 && isConflict(error):
        guard case let .create(recover) = retry else {
          XCTFail("\(label) failed: \(DocsRedact.redact(String(describing: error)))", file: file, line: line)
          return nil
        }
        return docsReadBackAfterConflict(label, recover: recover, timeout: timeout, file: file, line: line)
      case let .failure(error) where retry.retries(after: error) && attempt < attempts:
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

  private func isConflict(_ error: Error) -> Bool {
    error.pubNubError?.reason == .conflict
  }

  /// Reads the object back after a 409 on a retried create. The read's value stands for the create's result.
  private func docsReadBackAfterConflict<T>(
    _ label: String,
    recover: (@escaping (Result<T, Error>) -> Void) -> Void,
    timeout: TimeInterval,
    file: StaticString,
    line: UInt
  ) -> T? {
    var outcome: Result<T, Error>?
    let done = XCTestExpectation(description: "\(label), read back after a conflict")
    recover { result in
      outcome = result
      done.fulfill()
    }
    guard XCTWaiter().wait(for: [done], timeout: timeout) == .completed, let outcome else {
      XCTFail("\(label): the read back after a 409 conflict got no answer within \(timeout)s", file: file, line: line)
      return nil
    }
    switch outcome {
    case let .success(value):
      print("docs-snippets: \(label) already existed after an earlier attempt, read back")
      return value
    case let .failure(error):
      XCTFail(
        "\(label): the read back after a 409 conflict failed: \(DocsRedact.redact(String(describing: error)))",
        file: file,
        line: line
      )
      return nil
    }
  }

  /// Registers a cleanup that runs when the test ends, whatever the outcome, newest first and before clients stop.
  /// A 404 is silent. Any other failure prints one line and never fails the test.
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

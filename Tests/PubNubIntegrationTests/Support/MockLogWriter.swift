//
//  MockLogWriter.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import PubNubSDK

/// A `LogWriter` that keeps the text of every message it receives
///
/// A class, so the test reads the same messages the logger wrote to.
final class MockLogWriter: LogWriter {
  let executor: LogExecutable = LogExecutionType.sync(lock: NSRecursiveLock())
  let prefix: LogPrefix = .all

  private let lock = NSLock()
  private var capturedMessages: [String] = []

  /// The text of every message received so far
  var messages: [String] {
    lock.lock()
    defer { lock.unlock() }
    return capturedMessages
  }

  func send(message: @escaping @autoclosure () -> LogMessage, metadata: LogMetadata) {
    let text = message().description
    lock.lock()
    capturedMessages.append(text)
    lock.unlock()
  }
}

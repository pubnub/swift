//
//  LoggingDocsSnippetDeclarations.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

// snippet.import
import PubNubSDK
import Foundation

// snippet.end
// lint: compile-only the sample's import, compiled with the test target

// snippet.custom-log-writer
class CustomLogWriter: LogWriter {
  /// Required by LogWriter protocol. LogExecutable determines how log messages are processed.
  ///
  /// We recommend using our built-in LogExecutionType enum which provides three strategies:
  ///
  /// - .sync(lock: NSLocking): Processes logs synchronously with thread safety using a lock
  /// - .async(queue: DispatchQueue): Processes logs asynchronously in a background queue
  /// - .none: No special execution strategy; logs are processed directly (assuming your custom writer can send log messages thread-safely)
  public let executor: LogExecutable

  /// Required by LogWriter protocol. LogPrefix controls various details included in square brackets [] before the message:
  ///
  /// - .none: No prefixes
  /// - .level: Log level (e.g., [DEBUG], [INFO], [ERROR])
  /// - .date: Timestamp
  /// - .queue: Dispatch queue name
  /// - .thread: Thread name
  /// - .file: Source file name
  /// - .function: Function name
  /// - .line: Line number
  /// - .category: Log category (e.g., Networking, Crypto)
  /// - .all: Includes all prefixes
  ///
  /// We recommend using .all for troubleshooting as it provides complete context for each log message.
  public let prefix: LogPrefix

  init(prefix: LogPrefix = .all) {
    self.prefix = prefix
    self.executor = LogExecutionType.sync(lock: NSRecursiveLock())
  }

  // Required by LogWriter protocol. Put your custom logging logic here.
  public func send(
    message: @escaping @autoclosure () -> LogMessage,
    metadata: LogMetadata
  ) {
    // Custom logging logic here
  }
}
// snippet.end
// lint: used-by test_CustomLogWriterUsage_CustomWriter_ReceivesSDKLogLines

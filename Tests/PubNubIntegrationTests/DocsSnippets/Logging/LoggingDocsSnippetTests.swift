//
//  LoggingDocsSnippetTests.swift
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

import XCTest

/// Live tests for the logging samples of the docs.
///
/// The sample writers (`OSLogWriter`, the empty `CustomLogWriter`) do not expose what they receive. Where a sample sets a
/// custom writer, the test builds a client with the same levels and a recording subclass of that writer, makes one live
/// call, and asserts the SDK's log lines reached it. The level a sample sets is asserted on the sample's own client.
final class LoggingDocsSnippetTests: XCTestCase {
  func test_ConfigureLogging_AllLevels_ReportsLogLevelAll() throws {
    // Act
    // snippet.configure-logging
    let pubnub = PubNub(
      configuration: .init(
        publishKey: "demo",
        subscribeKey: "demo",
        userId: "myUniqueUserId"
      ),
      logger: PubNubLogger(levels: [.all])
    )
    // snippet.end

    // Assert
    XCTAssertEqual(pubnub.logLevel, .all)
    let live = try docsLiveCopy(of: pubnub.configuration, role: .open)
    let recorderMark = live.recorder.mark()
    let timetoken = docsSetUp("Time: the live copy of the sample's configuration") { done in
      live.pubnub.time { done($0) }
    }
    XCTAssertNotNil(timetoken)
    docsAssertRecorded("Time", in: live.recorder, since: recorderMark)
  }

  func test_OsLogWriter_AllLevelsWithOSLogWriter_ReportsLogLevelAll() throws {
    if #available(iOS 14.0, macOS 11.0, watchOS 7.0, tvOS 14.0, *) {
      // Act
      // snippet.os-log-writer
      let pubnub = PubNub(
        configuration: .init(
          publishKey: "demo",
          subscribeKey: "demo",
          userId: "myUniqueUserId"
        ),
        logger: PubNubLogger(
          levels: [.all],
          writers: [OSLogWriter()]
        )
      )
      // snippet.end

      // Assert
      XCTAssertEqual(pubnub.logLevel, .all)
      let live = try docsLiveCopy(of: pubnub.configuration, role: .open)
      let recorderMark = live.recorder.mark()
      let timetoken = docsSetUp("Time: the live copy of the sample's configuration") { done in
        live.pubnub.time { done($0) }
      }
      XCTAssertNotNil(timetoken)
      docsAssertRecorded("Time", in: live.recorder, since: recorderMark)
    }
  }

  func test_CombinedLogWriters_OsLogAndCustomWriter_ReportsLogLevelAll() throws {
    if #available(iOS 14.0, macOS 11.0, watchOS 7.0, tvOS 14.0, *) {
      // Arrange
      let client = try docsClient(.open)
      final class RecordingLogWriter: CustomLogWriter {
        private let lock = NSLock()
        private var stored: [String] = []

        var lines: [String] {
          lock.lock()
          defer { lock.unlock() }
          return stored
        }

        override func send(message: @escaping @autoclosure () -> LogMessage, metadata: LogMetadata) {
          let text = message().description
          lock.lock()
          stored.append(text)
          lock.unlock()
        }
      }
      let recording = RecordingLogWriter()
      let mirror = PubNub(
        configuration: client.pubnub.configuration,
        logger: PubNubLogger(levels: [.all], writers: [OSLogWriter(), recording])
      )

      // Act
      // snippet.combined-log-writers
      let pubnub = PubNub(
        configuration: .init(
          publishKey: "demo",
          subscribeKey: "demo",
          userId: "myUniqueUserId"
        ),
        logger: PubNubLogger(
          levels: [.all],
          writers: [
            OSLogWriter(),     // Apple's native logging
            CustomLogWriter()  // Your custom logger
          ]
        )
      )
      // snippet.end

      // Assert
      XCTAssertEqual(pubnub.logLevel, .all)
      let timetoken = docsSetUp("Time: the mirror client with the recording writer") { done in
        mirror.time { done($0) }
      }
      XCTAssertNotNil(timetoken)
      XCTAssertTrue(
        docsWaitUntil("SDK log lines reached the recording writer") { !recording.lines.isEmpty }
      )
    }
  }

  func test_CustomLogWriterUsage_CustomWriter_ReceivesSDKLogLines() throws {
    // Arrange
    let client = try docsClient(.open)
    final class RecordingLogWriter: CustomLogWriter {
      private let lock = NSLock()
      private var stored: [String] = []

      var lines: [String] {
        lock.lock()
        defer { lock.unlock() }
        return stored
      }

      override func send(message: @escaping @autoclosure () -> LogMessage, metadata: LogMetadata) {
        let text = message().description
        lock.lock()
        stored.append(text)
        lock.unlock()
      }
    }
    let recording = RecordingLogWriter()
    let mirror = PubNub(
      configuration: client.pubnub.configuration,
      logger: PubNubLogger(levels: [.all], writers: [recording])
    )

    // Act
    // snippet.custom-log-writer-usage
    let pubnub = PubNub(
      configuration: .init(
        publishKey: "demo",
        subscribeKey: "demo",
        userId: "myUniqueUserId"
      ),
      logger: PubNubLogger(
        levels: [.all],
        writers: [CustomLogWriter()]
      )
    )
    // snippet.end

    // Assert
    XCTAssertEqual(pubnub.logLevel, .all)
    let timetoken = docsSetUp("Time: the mirror client with the recording writer") { done in
      mirror.time { done($0) }
    }
    XCTAssertNotNil(timetoken)
    XCTAssertTrue(
      docsWaitUntil("SDK log lines reached the recording writer") { !recording.lines.isEmpty }
    )
  }

  func test_DisableLogging_LogLevelSetToEmpty_ReportsNoLogLevel() throws {
    // Arrange
    let client = try docsClient(.open)
    let pubnub = client.pubnub
    pubnub.logLevel = .all

    // Act
    // snippet.disable-logging
    // Method 1: Set to .none explicitly
    pubnub.logLevel = [.none]
    // Method 2: Use an empty set to disable all logging
    pubnub.logLevel = []
    // snippet.end

    // Assert
    XCTAssertEqual(pubnub.logLevel, [])
  }

  func test_LogLevelsAll_LoggerExpression_KeepsAllLevels() throws {
    // Act
    // snippet.log-levels-all
    // Enable all logging levels - this captures everything including debug information
    // Useful during development to see all SDK operations
    PubNubLogger(levels: [.all])
    // snippet.end

    // Assert
    XCTAssertEqual(PubNubLogger(levels: [.all]).levels, .all)
  }

  func test_LogLevelsError_LoggerExpression_KeepsErrorLevel() throws {
    // Act
    // snippet.log-levels-error
    // Enable only error logging - captures only critical errors
    // Useful for production environments where you only want to know about serious issues
    PubNubLogger(levels: [.error])
    // snippet.end

    // Assert
    XCTAssertEqual(PubNubLogger(levels: [.error]).levels, .error)
  }

  func test_LogLevelsNonDebug_LoggerExpression_KeepsNonDebugLevels() throws {
    // Act
    // snippet.log-levels-non-debug
    // Enable all standard logging levels except debug information
    // This gives good visibility without excessive detail
    // - .log: Standard log messages
    // - .error: Error messages
    // - .warn: Warning messages
    // - .event: Significant event notifications
    // - .info: Informational messages
    PubNubLogger(levels: [.error, .warn, .event, .info])
    // snippet.end

    // Assert
    XCTAssertEqual(PubNubLogger(levels: [.error, .warn, .event, .info]).levels, [.error, .warn, .event, .info])
  }
}

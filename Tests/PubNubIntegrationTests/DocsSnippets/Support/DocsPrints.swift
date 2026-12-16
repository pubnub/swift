//
//  DocsPrints.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import XCTest

/// Captures what the process writes to standard output, so a test can see the `print` of a sample.
///
/// Start it before the sample's trigger and stop it before any XCTest assertion. `stop()` restores standard output
/// on every path and echoes the captured bytes back to it, so the run log keeps them.
final class DocsStdoutCapture {
  private let lock = NSLock()
  private let readerFinished = DispatchSemaphore(value: 0)
  private var bytes: [UInt8] = []
  private var isCapturing = false
  private var savedOutput: Int32 = -1
  private var readEnd: Int32 = -1

  /// The text printed since `start()`. Flushes the stdout buffer first, so a `print` is visible as soon as it is made.
  var text: String {
    fflush(stdout)
    lock.lock()
    defer { lock.unlock() }
    return String(bytes: bytes, encoding: .utf8) ?? ""
  }

  /// Redirects file descriptor 1 into a pipe. Returns `false` when the redirect could not be made.
  func start() -> Bool {
    lock.lock()
    let alreadyCapturing = isCapturing
    lock.unlock()
    guard !alreadyCapturing else {
      return true
    }
    var descriptors: [Int32] = [0, 0]
    guard pipe(&descriptors) == 0 else {
      return false
    }
    fflush(stdout)
    let saved = dup(STDOUT_FILENO)
    guard saved >= 0, dup2(descriptors[1], STDOUT_FILENO) >= 0 else {
      if saved >= 0 {
        close(saved)
      }
      close(descriptors[0])
      close(descriptors[1])
      return false
    }
    // File descriptor 1 is now the only write end of the pipe, so closing this copy keeps the reader's EOF exact.
    close(descriptors[1])
    lock.lock()
    savedOutput = saved
    readEnd = descriptors[0]
    isCapturing = true
    lock.unlock()

    let reader = descriptors[0]
    let finished = readerFinished
    let thread = Thread { [weak self] in
      var chunk = [UInt8](repeating: 0, count: 4096)
      let capacity = chunk.count
      while true {
        let count = read(reader, &chunk, capacity)
        if count <= 0 {
          break
        }
        self?.append(Array(chunk[0..<count]))
      }
      finished.signal()
    }
    thread.start()
    return true
  }

  /// Restores standard output, waits for the reader to reach the end of the pipe, echoes the captured bytes and
  /// returns them. Calling it again after the first stop only returns the text.
  @discardableResult
  func stop() -> String {
    lock.lock()
    let wasCapturing = isCapturing
    isCapturing = false
    let output = savedOutput
    let input = readEnd
    lock.unlock()
    guard wasCapturing else {
      return text
    }

    fflush(stdout)
    dup2(output, STDOUT_FILENO)
    close(output)
    if readerFinished.wait(timeout: .now() + 5) == .success {
      close(input)
    }

    lock.lock()
    let captured = bytes
    lock.unlock()
    FileHandle.standardOutput.write(Data(captured))
    return String(bytes: captured, encoding: .utf8) ?? ""
  }

  private func append(_ chunk: [UInt8]) {
    lock.lock()
    bytes.append(contentsOf: chunk)
    lock.unlock()
  }
}

extension XCTestCase {
  /// Starts capturing standard output for a sample that only prints. The capture stops at the end of the test.
  func docsCaptureStdout(file: StaticString = #filePath, line: UInt = #line) -> DocsStdoutCapture {
    let capture = DocsStdoutCapture()
    XCTAssertTrue(capture.start(), "could not redirect standard output to capture the sample's print", file: file, line: line)
    addTeardownBlock {
      capture.stop()
    }
    return capture
  }

  /// Waits until the captured standard output satisfies `matching`, spinning the run loop like `docsWaitUntil`.
  /// Returns whether it did in time. The caller asserts the captured text after stopping the capture.
  @discardableResult
  func docsWaitForPrint(
    _ description: String,
    in capture: DocsStdoutCapture,
    timeout: TimeInterval = 15,
    matching: @escaping (String) -> Bool
  ) -> Bool {
    docsWaitUntil(description, timeout: timeout) {
      matching(capture.text)
    }
  }

  /// Waits until the captured standard output contains `text`. See ``docsWaitForPrint(_:in:timeout:matching:)``.
  @discardableResult
  func docsWaitForPrint(containing text: String, in capture: DocsStdoutCapture, timeout: TimeInterval = 15) -> Bool {
    docsWaitForPrint("print containing \"\(text)\"", in: capture, timeout: timeout) { $0.contains(text) }
  }
}

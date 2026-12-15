//
//  DocsWait.swift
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

/// Wait helpers for docs snippet tests.
///
/// Every wait spins the main run loop through `XCTestCase.wait(for:timeout:)`, so completions and listener
/// events that the SDK delivers on `DispatchQueue.main` arrive while the test waits. None of them sleeps.
/// A timeout message says what the client saw (`describe`), so a CI failure needs no second run to diagnose.
extension XCTestCase {
  /// Waits until `condition` holds, checking every `interval` seconds. Returns whether it held in time.
  @discardableResult
  func docsWaitUntil(
    _ description: String,
    timeout: TimeInterval = 15,
    interval: TimeInterval = 0.05,
    condition: @escaping () -> Bool
  ) -> Bool {
    if condition() {
      return true
    }
    let done = XCTestExpectation(description: description)
    let timer = DispatchSource.makeTimerSource(queue: .main)
    timer.schedule(deadline: .now() + interval, repeating: interval)
    timer.setEventHandler {
      if condition() {
        timer.cancel()
        done.fulfill()
      }
    }
    timer.resume()
    let result = XCTWaiter().wait(for: [done], timeout: timeout)
    timer.cancel()
    return result == .completed
  }

  /// Waits for the recorder's requests named `name` (router category or service) that were made after `mark`, and
  /// asserts they succeeded. Requests recorded before `mark` (setup, retries, polling) are not counted.
  ///
  /// This is the check that a sample's own call worked, since samples only `print` their result. Take `mark` with
  /// `recorder.mark()` directly before the sample's region.
  @discardableResult
  func docsAssertRecorded(
    _ name: String,
    in recorder: DocsRequestRecorder,
    since mark: Int,
    count: Int = 1,
    timeout: TimeInterval = 15,
    file: StaticString = #filePath,
    line: UInt = #line
  ) -> [DocsRecordedRequest] {
    let arrived = docsWaitUntil("\(count) \(name) request(s) completed", timeout: timeout) {
      recorder.records(named: name, since: mark).count >= count
    }
    let matching = recorder.records(named: name, since: mark)
    guard arrived else {
      XCTFail("expected \(count) \(name) request(s) within \(timeout)s, recorded:\n\(recorder.summary)", file: file, line: line)
      return matching
    }
    for record in matching where !record.succeeded {
      XCTFail("the sample's \(name) request failed: \(record)", file: file, line: line)
    }
    return matching
  }

  /// Repeats a service read until `accept` holds once. For a state change that the read will eventually show.
  func docsEventually<T>(
    _ description: String,
    timeout: TimeInterval = 15,
    interval: TimeInterval = 0.75,
    read: @escaping (@escaping (Result<T, Error>) -> Void) -> Void,
    accept: @escaping (T) -> Bool,
    describe: @escaping () -> String = { "" },
    file: StaticString = #filePath,
    line: UInt = #line
  ) -> T? {
    docsPoll(
      description,
      passes: 1,
      timeout: timeout,
      interval: interval,
      read: read,
      accept: accept,
      describe: describe,
      file: file,
      line: line
    )
  }

  /// Repeats a service read until `accept` holds on `passes` consecutive reads (replica lag).
  /// Use it before a one-shot read that a sample makes and the test asserts exactly.
  func docsSettled<T>(
    _ description: String,
    passes: Int = 3,
    timeout: TimeInterval = 15,
    interval: TimeInterval = 0.75,
    read: @escaping (@escaping (Result<T, Error>) -> Void) -> Void,
    accept: @escaping (T) -> Bool,
    describe: @escaping () -> String = { "" },
    file: StaticString = #filePath,
    line: UInt = #line
  ) -> T? {
    docsPoll(
      description,
      passes: passes,
      timeout: timeout,
      interval: interval,
      read: read,
      accept: accept,
      describe: describe,
      file: file,
      line: line
    )
  }

  // swiftlint:disable:next function_parameter_count
  private func docsPoll<T>(
    _ description: String,
    passes: Int,
    timeout: TimeInterval,
    interval: TimeInterval,
    read: @escaping (@escaping (Result<T, Error>) -> Void) -> Void,
    accept: @escaping (T) -> Bool,
    describe: @escaping () -> String,
    file: StaticString,
    line: UInt
  ) -> T? {
    let deadline = Date().addingTimeInterval(timeout)
    var streak = 0
    var attempts = 0
    // The result of the last attempt that was answered in time. Assigned only after a successful wait.
    var lastAnswered: Result<T, Error>?

    while Date() < deadline {
      attempts += 1
      // Per attempt, so a late answer from a timed-out read writes only its own variable.
      var attemptResult: Result<T, Error>?
      let answered = XCTestExpectation(description: "\(description), read \(attempts)")
      read { result in
        attemptResult = result
        answered.fulfill()
      }
      guard XCTWaiter().wait(for: [answered], timeout: min(10, max(1, deadline.timeIntervalSinceNow))) == .completed else {
        streak = 0
        continue
      }
      lastAnswered = attemptResult
      if case let .success(value) = attemptResult, accept(value) {
        streak += 1
        if streak >= passes {
          return value
        }
      } else {
        streak = 0
      }
      docsPause(interval)
    }

    let lastText = lastAnswered.map { DocsRedact.redact(String(describing: $0)) } ?? "no answer"
    XCTFail(
      "\(description): not \(passes) passing read(s) in a row within \(timeout)s after \(attempts) reads. "
        + "Last: \(lastText). \(describe())",
      file: file,
      line: line
    )
    return nil
  }

  /// Lets the run loop process events for `seconds`. Only between polls of a read, never to wait for a result.
  func docsPause(_ seconds: TimeInterval) {
    let elapsed = XCTestExpectation(description: "pause \(seconds)s")
    DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { elapsed.fulfill() }
    _ = XCTWaiter().wait(for: [elapsed], timeout: seconds + 5)
  }

  /// An expectation fulfilled when `pubnub` reports it is connected and subscribed to every one of `channels` and `groups`.
  ///
  /// Register it before the sample subscribes. Statuses are not replayed.
  func docsExpectConnected(
    _ pubnub: PubNub,
    channels: [String] = [],
    groups: [String] = []
  ) -> XCTestExpectation {
    let connected = XCTestExpectation(description: "connected to \(channels) \(groups)")
    connected.assertForOverFulfill = false
    let listener = StatusListener { [weak pubnub] status in
      guard let pubnub, status.isActive else {
        return
      }
      let subscribedChannels = Set(pubnub.subscribedChannels)
      let subscribedGroups = Set(pubnub.subscribedChannelGroups)
      if subscribedChannels.isSuperset(of: channels), subscribedGroups.isSuperset(of: groups) {
        connected.fulfill()
      }
    }
    pubnub.addStatusListener(listener)
    return connected
  }
}

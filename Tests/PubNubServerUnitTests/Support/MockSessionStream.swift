//
//  MockSessionStream.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import PubNubSDK

/// Records how many URL session tasks a session creates, and how many times it retries a request
final class MockSessionStream: SessionStream {
  let uuid = UUID()

  private let lock = NSLock()
  private var recordedTaskCount = 0
  private var recordedRetryCount = 0

  /// The number of URL session tasks created, one for each request sent
  var taskCount: Int {
    lock.lock()
    defer { lock.unlock() }
    return recordedTaskCount
  }

  var retryCount: Int {
    lock.lock()
    defer { lock.unlock() }
    return recordedRetryCount
  }

  func emitRequest(_: RequestReplaceable, didCreate _: URLSessionTask) {
    lock.lock()
    defer { lock.unlock() }
    recordedTaskCount += 1
  }

  func emitRequestIsRetrying(_: RequestReplaceable) {
    lock.lock()
    defer { lock.unlock() }
    recordedRetryCount += 1
  }

  func emitURLSession(_: URLSession, didReceive _: URLAuthenticationChallenge) {}
}

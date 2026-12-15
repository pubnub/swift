//
//  ExpectorNetworkResponseLogWriter.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import PubNubSDK

/// A `LogWriter` that hands the URL and HTTP status of every network response the logger writes to a callback,
/// which asserts on it and fulfills the test's expectation; it records nothing itself
///
/// Needs a logger whose levels include `.trace`, the level at which the Core SDK logs network responses.
final class ExpectorNetworkResponseLogWriter: LogWriter {
  /// The URL and HTTP status of a logged network response
  struct Response: Decodable {
    let url: String
    let status: Int
  }

  let executor: LogExecutable = LogExecutionType.sync(lock: NSRecursiveLock())
  let prefix: LogPrefix = .all

  private let onResponse: (Response) -> Void

  /// - Parameter onResponse: Called with every logged network response, on the queue that logged it
  init(onResponse: @escaping (Response) -> Void) {
    self.onResponse = onResponse
  }

  func send(message: @escaping @autoclosure () -> LogMessage, metadata: LogMetadata) {
    guard
      case let .networkResponse(networkResponse) = message().message,
      let data = try? JSONEncoder().encode(networkResponse),
      let response = try? JSONDecoder().decode(Response.self, from: data)
    else {
      return
    }

    onResponse(response)
  }
}

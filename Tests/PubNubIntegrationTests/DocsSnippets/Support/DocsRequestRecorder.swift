//
//  DocsRequestRecorder.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import PubNubSDK

/// One completed HTTP request of a docs client.
struct DocsRecordedRequest: CustomStringConvertible {
  /// The router category the SDK assigns, for example `Publish`
  let category: String
  /// The PubNub service, for example `Publish`, `History`, `Data Sync`
  let service: String
  let method: String
  /// The URL path with every key value redacted
  let path: String
  let statusCode: Int?
  let error: Error?

  var succeeded: Bool {
    error == nil && (statusCode.map { (200..<300).contains($0) } ?? false)
  }

  var description: String {
    let status = statusCode.map(String.init) ?? "no status"
    let failure = error.map { ", error \(DocsRedact.redact(String(describing: $0)))" } ?? ""
    return "\(category) \(method) \(path) -> \(status)\(failure)"
  }
}

/// Records every request a docs client makes, through the public `SessionStream` hook of `HTTPSession`.
///
/// Most docs samples handle their result with a `print` only, so a failed call would pass unnoticed.
/// The test injects a client built with this recorder outside the markers, and asserts the recorded result after the region.
/// A class because the SDK holds the stream by reference and calls it from its session queue.
final class DocsRequestRecorder: SessionStream {
  let uuid = UUID()
  private let lock = NSLock()
  private var storage: [DocsRecordedRequest] = []

  var records: [DocsRecordedRequest] {
    lock.lock()
    defer { lock.unlock() }
    return storage
  }

  /// The records whose router category or service equals `name`, oldest first.
  func records(named name: String) -> [DocsRecordedRequest] {
    records.filter { $0.category == name || $0.service == name }
  }

  /// The number of records so far. Take it directly before a sample's region and pass it to `docsAssertRecorded(since:)`.
  func mark() -> Int {
    lock.lock()
    defer { lock.unlock() }
    return storage.count
  }

  /// The records made after `mark` whose router category or service equals `name`, oldest first.
  func records(named name: String, since mark: Int) -> [DocsRecordedRequest] {
    records.dropFirst(mark).filter { $0.category == name || $0.service == name }
  }

  /// A one-line summary of everything recorded, for failure messages.
  var summary: String {
    let all = records
    return all.isEmpty ? "no request recorded" : all.map(\.description).joined(separator: "\n")
  }

  func emitRequest(_ request: RequestReplaceable, didComplete task: URLSessionTask) {
    append(request, task: task, error: nil)
  }

  func emitRequest(_ request: RequestReplaceable, didComplete task: URLSessionTask, with error: Error) {
    append(request, task: task, error: error)
  }

  // No-op: the recorder reads request outcomes from the task. Authentication challenges are not recorded.
  func emitURLSession(_: URLSession, didReceive _: URLAuthenticationChallenge) { /* no-op */ }

  private func append(_ request: RequestReplaceable, task: URLSessionTask, error: Error?) {
    let response = task.response as? HTTPURLResponse
    let record = DocsRecordedRequest(
      category: request.router.category,
      service: request.router.service.rawValue,
      method: request.urlRequest?.httpMethod ?? request.router.method.rawValue,
      path: DocsRedact.redact(task.originalRequest?.url?.path ?? ""),
      statusCode: response?.statusCode ?? request.urlResponse?.statusCode,
      error: error
    )
    lock.lock()
    storage.append(record)
    lock.unlock()
  }
}

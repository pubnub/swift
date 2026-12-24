//
//  HTTPSessionDelegate.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

/// A protocol defining a bridge to an implementation of `URLSessionDataDelegate` for receiving delegation events
public class HTTPSessionDelegate: NSObject {
  /// The adapter that maps `URLSessionDataDelegate` events to `SessionStateBridge` events
  weak var sessionBridge: SessionStateBridge?
  /// The logger to be used for the `HTTPSessionDelegate`
  var logger: PubNubLogger?
}

extension HTTPSessionDelegate: URLSessionDataDelegate {
  // MARK: - URLSessionDelegate

  // Task was invalidated by the session directly
  public func urlSession(_ session: URLSession, didBecomeInvalidWithError error: Error?) {
    // `HTTPSession.resetConnections()` invalidates the session it has just replaced; its replacement is in use
    if let sessionBridge = sessionBridge, !sessionBridge.isCurrent(session) { return }

    logger?.info(
      .customObject(
        .init(
          operation: "session-invalidated",
          details: "URLSession invalidated",
          arguments: [
            ("sessionID", String(describing: self.sessionBridge?.sessionID)),
            ("hasError", error != nil),
            ("errorDomain", (error as NSError?)?.domain ?? "No error domain"),
            ("errorCode", (error as NSError?)?.code ?? 0)
          ]
        )
      ),
      category: .networking
    )

    logger?.trace(
      .customObject(
        .init(
          operation: "session-invalidated",
          details: "Session Invalidated",
          arguments: [
            ("sessionID", String(describing: self.sessionBridge?.sessionID)),
            ("error", error?.localizedDescription ?? "No error")
          ]
        )
      ),
      category: .networking
    )

    // Set invalidated in case this happened unexpectedly
    sessionBridge?.isInvalidated = true
    sessionBridge?.sessionInvalidated(with: error)
  }

  // Called when the request fails.
  public func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
    // Lookup the request
    guard let request = sessionBridge?.request(for: task) else {
      // Every task that `HTTPSession.resetConnections()` abandons ends this way
      if let sessionBridge = sessionBridge, !sessionBridge.isCurrent(session) { return }

      logger?.warn(
        .customObject(
          .init(
            operation: "orphaned-task-completion",
            details: "URLSessionTask completed without matching request",
            arguments: [("taskIdentifier", task.taskIdentifier)]
          )
        ), category: .networking
      )
      return
    }

    if let error = error {
      if error.isCancellationError {
        request.cancel(PubNubError(.clientCancelled, router: request.router, underlying: error))
      } else {
        request.didComplete(task, with: error)
      }
    } else {
      request.didComplete(task)
    }

    // Remove request/task from list
    sessionBridge?.didComplete(task)
    sessionBridge?.sessionStream?.emitURLSession(session, task: task, didCompleteWith: error)
  }

  // MARK: - URLSessionDataDelegate

  public func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
    if let request = sessionBridge?.request(for: dataTask) {
      request.didReceive(data: data)
    }

    sessionBridge?.sessionStream?.emitURLSession(session, dataTask: dataTask, didReceive: data)
  }

  #if !os(watchOS)

  public func urlSession(_: URLSession, task: URLSessionTask, didFinishCollecting metrics: URLSessionTaskMetrics) {
    logger?.trace(
      .customObject(
        .init(
          operation: "session-network-transport",
          details: "Negotiated \(metrics.transactionMetrics.last?.networkProtocolName?.lowercased() ?? "unknown")",
          arguments: [
            ("sessionID", String(describing: self.sessionBridge?.sessionID)),
            ("requestID", String(describing: self.sessionBridge?.request(for: task)?.requestID)),
            ("taskIdentifier", task.taskIdentifier)
          ]
        )
      ),
      category: .networking
    )
  }

  #endif

  public func urlSession(
    _ session: URLSession,
    didReceive challenge: URLAuthenticationChallenge,
    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
  ) {
    sessionBridge?.sessionStream?.emitURLSession(session, didReceive: challenge)
    completionHandler(.performDefaultHandling, nil)
  }
}

/// A bridge between a `Session` and a corresponding `SessionDelegate`
protocol SessionStateBridge: AnyObject {
  /// The value that uniquely identifies the `Session`
  var sessionID: UUID { get }
  /// The event stream that session activity status will emit to
  var sessionStream: SessionStream? { get }
  /// True if the underlying session is invalidated and can no longer perform requests
  var isInvalidated: Bool { get set }

  /// Performs a lookup to find the associated `Request` for a given `URLSessionTask`
  ///
  /// - Parameter for: The `URLSessionTask` used as a lookup key
  /// - Returns: The `Request` that is associated with the given `URLSessionTask`
  func request(for task: URLSessionTask) -> RequestReplaceable?
  /// Event that notifies a given `URLSessionTask` has completed
  func didComplete(_ task: URLSessionTask)
  /// False for a `URLSession` that has been replaced by another
  func isCurrent(_ session: URLSession) -> Bool
  /// Event that notifies the underlying `URLSession` has become invalid
  func sessionInvalidated(with error: Error?)
}

extension HTTPSession: SessionStateBridge {
  func request(for task: URLSessionTask) -> RequestReplaceable? {
    return taskToRequest[task]
  }

  func isCurrent(_ session: URLSession) -> Bool {
    return (self.session as? URLSession).map { $0 === session } ?? true
  }

  func didComplete(_ task: URLSessionTask) {
    // Cleanup the task/requst map
    taskToRequest.removeValue(forKey: task)
  }

  func sessionInvalidated(with error: Error?) {
    // Notify the requests that the tasks have been invalidated
    taskToRequest.values.forEach {
      $0.cancel(PubNubError(.sessionInvalidated, router: $0.router, underlying: error))
    }

    // Clean up the task dictionary
    taskToRequest.removeAll()
  }
}

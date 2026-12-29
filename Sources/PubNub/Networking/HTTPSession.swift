//
//  HTTPSession.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

// MARK: - PubNub Networking

/// An object that coordinates a group of related network data transfer tasks.
public final class HTTPSession {
  /// The unique identifier for this object
  public let sessionID = UUID()
  /// The underlying `URLSession` used to execute the network tasks
  public var session: URLSessionReplaceable {
    currentSession.lockedRead { $0 }
  }

  /// Holds `session`. Its lock also covers invalidating the session, replacing it and creating tasks on it
  private let currentSession: Atomic<URLSessionReplaceable>
  /// The dispatch queue used to execute session operations
  public let sessionQueue: DispatchQueue
  /// The dispatch queue used to execute request operations
  let requestQueue: DispatchQueue
  /// The state that tracks the validity of the underlying `URLSessionReplaceable`
  let invalidationState = AtomicInt(0)
  /// The delegate that receives incoming network transmissions
  weak var delegate: HTTPSessionDelegate?
  /// The event stream that session activity status will emit to
  public var sessionStream: SessionStream?
  /// The `RequestOperator` that is attached to every request
  public var defaultRequestOperator: RequestOperator?
  /// The logger used to log events in this session
  public var logger: PubNubLogger
  /// The collection of associations between `URLSessionTask` and their corresponding `Request`
  var taskToRequest: [URLSessionTask: RequestReplaceable] = [:]
  /// Retries waiting out their delay, by request. Used on `sessionQueue` only
  private var scheduledRetries: [UUID: (request: RequestReplaceable, work: DispatchWorkItem)] = [:]
  /// How many times the connections have been reset
  private let resetCount = AtomicInt(0)
  /// Default HTTPSession configuration for PubNub REST endpoints
  static var pubnub = HTTPSession(configuration: .pubnub)

  init(
    session: URLSessionReplaceable,
    delegate: HTTPSessionDelegate,
    logger: PubNubLogger,
    sessionQueue: DispatchQueue,
    requestQueue: DispatchQueue? = nil,
    sessionStream: SessionStream? = nil
  ) {
    precondition(
      session.delegateQueue.underlyingQueue === sessionQueue,
      "Session.sessionQueue must be the same DispatchQueue used as the URLSession.delegate underlyingQueue"
    )

    self.currentSession = Atomic(session)
    self.logger = logger
    self.sessionQueue = sessionQueue
    self.requestQueue = requestQueue ?? DispatchQueue(label: "com.pubnub.session.requestQueue", target: sessionQueue)
    self.delegate = delegate
    self.sessionStream = sessionStream

    delegate.sessionBridge = self
    delegate.logger = logger
  }

  public convenience init(
    configuration: URLSessionConfiguration = .ephemeral,
    delegate: HTTPSessionDelegate = HTTPSessionDelegate(),
    sessionQueue: DispatchQueue = DispatchQueue(label: "com.pubnub.session.sessionQueue"),
    requestQueue: DispatchQueue? = nil,
    sessionStream: SessionStream? = nil
  ) {
    let delegateQueue = OperationQueue(
      maxConcurrentOperationCount: 1,
      underlyingQueue: sessionQueue,
      name: "org.pubnub.httpClient.URLSessionReplaceableDelegate"
    )

    let session = URLSession(
      configuration: configuration,
      delegate: delegate,
      delegateQueue: delegateQueue
    )

    session.sessionDescription = "Underlying URLSession for: com.pubnub.session"

    self.init(
      session: session,
      delegate: delegate,
      logger: PubNubLogger.defaultLogger(),
      sessionQueue: sessionQueue,
      requestQueue: requestQueue,
      sessionStream: sessionStream
    )
  }

  deinit {
    logger.info(
      .customObject(
        .init(
          operation: "session-deinit",
          details: "Session Destroyed",
          arguments: [("sessionID", self.sessionID), ("activeRequests", self.taskToRequest.values.map { $0.requestID })]
        )
      ),
      category: .networking
    )

    for value in taskToRequest.values {
      value.cancel(PubNubError(.sessionDeinitialized, router: value.router))
    }

    invalidateAndCancel()
  }

  // MARK: - Self Operators

  /// The method used to set the default `RequestOperator`
  ///
  /// - parameter requestOperator: The default `RequestOperator`
  /// - returns: This `Session` object
  public func usingDefault(requestOperator: RequestOperator?) -> Self {
    defaultRequestOperator = requestOperator
    return self
  }

  /// The method used to set the logger
  ///
  /// - Parameter logger: The logger to be used
  /// - Returns: This `Session` object
  public func usingDefault(logger: PubNubLogger) -> Self {
    self.logger = logger
    self.delegate?.logger = logger
    return self
  }

  // MARK: - Perform Request

  /// Creates and performs a request using the provided router
  ///
  /// - Parameters:
  ///   -  with: The `Router` used to create the `Request`
  ///   -  requestOperator: The operator specific to this `Request`
  /// - Returns: This created `Request`
  public func request(
    with router: HTTPRouter,
    requestOperator: RequestOperator? = nil
  ) -> RequestReplaceable {
    let request = Request(
      with: router,
      requestQueue: sessionQueue,
      sessionStream: sessionStream,
      requestOperator: requestOperator,
      delegate: self,
      createdBy: sessionID,
      logger: logger
    )

    perform(request)

    return request
  }

  // MARK: Internal Methods

  func perform(_ request: RequestReplaceable) {
    requestQueue.async {
      // Ensure that the request hasn't been cancelled
      if request.isCancelled { return }

      self.perform(request, urlRequest: request.router)
    }
  }

  func perform(_ request: RequestReplaceable, urlRequest convertible: URLRequestConvertible) {
    // Perform the request.  (SessionDelegate will emit the response)
    let urlRequest: URLRequest

    // Create the URLRequest
    switch convertible.asURLRequest {
    case let .success(convertURLRequest):
      urlRequest = convertURLRequest
      sessionQueue.async {
        request.didCreate(convertURLRequest)
      }
    case let .failure(error):
      sessionQueue.async {
        request.didFailToCreateURLRequest(with: error)
      }
      return
    }

    // Ensure that the request hasn't been cancelled
    if request.isCancelled { return }

    // Perform any provided request mutations
    sessionQueue.async { [weak self] in
      if let strongSelf = self, let mutator = strongSelf.mutator(for: request) {
        mutator.mutate(urlRequest, for: strongSelf) { result in
          switch result {
          case let .success(mutatedRequest):
            request.didMutate(urlRequest, to: mutatedRequest)
            self?.didCreateURLRequest(mutatedRequest, for: request)
          case let .failure(error):
            request.didFailToMutate(urlRequest, with: error)
          }
        }
      } else {
        self?.didCreateURLRequest(urlRequest, for: request)
      }
    }
  }

  /// True if the underlying session is invalidated and can no longer perform requests
  var isInvalidated: Bool {
    get {
      return invalidationState.isEqual(to: 1)
    }
    set {
      invalidationState.bitwiseOrAssignemnt(newValue ? 1 : 0)
    }
  }

  func didCreateURLRequest(_ urlRequest: URLRequest, for request: RequestReplaceable) {
    if request.isCancelled { return }

    // Leak inside URLSession; passing in copy to avoid passing in managed objects
    let urlRequestCopy = urlRequest

    // URLSession doesn't provide a way to check if it's invalidated,
    // so we lock to avoid crashes from creating tasks while invalidated
    let task = currentSession.lockedRead { session in
      isInvalidated ? nil : session.dataTask(with: urlRequestCopy)
    }
    if let task = task {
      taskToRequest[task] = request
      request.didCreate(task)
    } else {
      logger.warn(
        .customObject(
          .init(
            operation: "session-create-task",
            details: "Attempted to create task from invalidated session",
            arguments: [("sessionID", self.sessionID)]
          )
        ),
        category: .networking
      )
    }
  }

  func mutator(for request: RequestReplaceable) -> RequestMutator? {
    if let requestOperator = request.requestOperator, let sessionOperator = defaultRequestOperator {
      return MultiplexRequestOperator(operators: [requestOperator, sessionOperator])
    } else {
      return request.requestOperator ?? defaultRequestOperator
    }
  }

  func retrier(for request: RequestReplaceable) -> RequestRetrier? {
    if let requestOperator = request.requestOperator, let sessionOperator = defaultRequestOperator {
      return MultiplexRequestOperator(operators: [requestOperator, sessionOperator])
    } else {
      return request.requestOperator ?? defaultRequestOperator
    }
  }

  /// Cancels all outstanding tasks and then invalidates the session.
  ///
  /// Once invalidated, references to the delegate and callback objects are broken.
  /// After invalidation, session objects cannot be reused.
  /// - Important: Calling this method on the session returned by the shared method has no effect.
  public func invalidateAndCancel() {
    // Ensure that we lock out task creation, and replacing the session, prior to invalidating
    let session = currentSession.lockedRead { session -> URLSessionReplaceable in
      isInvalidated = true
      return session
    }
    session.invalidateAndCancel()
  }

  /// Abandons every open connection, so that later requests are made on new ones.
  ///
  /// Subscribe requests and presence heartbeats in flight are sent again, whatever their retry policy. Other requests
  /// in flight fail with `URLError.networkConnectionLost`. Those that `defaultRequestOperator` or their own operator
  /// would retry are retried at once, as are those already waiting to be retried after a network error.
  ///
  /// Has no effect on a session that has been invalidated or that makes its requests in the background.
  public func resetConnections() {
    sessionQueue.async { [weak self] in
      self?.replaceURLSession()
    }
  }

  private func replaceURLSession() {
    let abandoned = session
    if isInvalidated || abandoned.makesBackgroundRequests { return }

    // `URLSession` keeps using an HTTP/2 connection that no longer answers, even after `flush()` or `reset()`
    var replacement = type(of: abandoned).init(
      configuration: abandoned.configuration,
      delegate: abandoned.delegate,
      delegateQueue: abandoned.delegateQueue
    )
    replacement.sessionDescription = abandoned.sessionDescription

    let isReplaced = currentSession.lockedWrite { session -> Bool in
      if isInvalidated { return false }
      session = replacement
      return true
    }
    if !isReplaced {
      // Invalidated in the meantime, together with the session that was to be replaced
      replacement.invalidateAndCancel()
      return
    }

    // Forget the tasks first: the abandoned session reports each as cancelled, which would end its request
    let stranded = taskToRequest
    taskToRequest.removeAll()
    abandoned.invalidateAndCancel()

    // A delay that follows a response (an HTTP 429, for example) was asked for by the server: leave it
    let waiting = scheduledRetries.values.filter { $0.request.urlResponse == nil }
    waiting.forEach {
      $0.work.perform()
      $0.work.cancel()
    }

    // A cancelled request is already on its way to finish with the reason it was cancelled for
    for (task, request) in stranded where !request.isCancelled {
      if request.router.continuesAfterConnectionReset {
        // Nothing failed: send it again whatever its retry policy says, and without using up one of its retries
        sessionStream?.emitRequestIsRetrying(request)
        perform(request)
        continue
      }
      request.didComplete(task, with: URLError(.networkConnectionLost))
    }
    // Last, so that the failures above count as earlier than this reset
    resetCount.increment()
  }
}

// MARK: - RequestDelegate

extension HTTPSession: RequestDelegate {
  func retryResult(
    for request: RequestReplaceable,
    dueTo error: Error,
    andPrevious _: Error?,
    completion: @escaping (Result<TimeInterval, Error>) -> Void
  ) {
    // Immediately return error if we don't have any retry logic
    guard let retrier = retrier(for: request) else {
      sessionQueue.async { completion(.failure(error)) }
      return
    }

    let resetCountAtFailure = resetCount.get()

    logger.trace(
      .customObject(
        .init(
          operation: "session-retry",
          details: "Retrying request",
          arguments: [
            ("requestID", request.requestID),
            ("error", error)
          ]
        )
      ), category: .networking
    )

    retrier.retry(request, for: self, dueTo: error) { [weak self] retryResult in
      self?.sessionQueue.async {
        let skipDelay = self?.skipsRetryDelay(of: request, failedAt: resetCountAtFailure) ?? false
        completion(skipDelay ? retryResult.map { _ in 0 } : retryResult)
      }
    }
  }

  /// Whether the connections have been reset since `request` failed, so that waiting any longer serves no purpose
  private func skipsRetryDelay(of request: RequestReplaceable, failedAt resetCountAtFailure: Int32) -> Bool {
    // A delay that follows a response (an HTTP 429, for example) was asked for by the server: keep it
    resetCount.get() != resetCountAtFailure && request.urlResponse == nil
  }

  func retryRequest(_ request: RequestReplaceable, withDelay timeDelay: TimeInterval?) {
    let resetCountAtDecision = resetCount.get()

    sessionQueue.async {
      let retry: () -> Void = {
        if request.isCancelled { return }

        request.prepareForRetry()

        self.perform(request)
      }

      if let retryDelay = timeDelay, retryDelay > 0,
         !self.skipsRetryDelay(of: request, failedAt: resetCountAtDecision) {
        let work = DispatchWorkItem { [weak self] in
          // Nil if `resetConnections()` has already run it
          if self?.scheduledRetries.removeValue(forKey: request.requestID) != nil { retry() }
        }
        self.scheduledRetries[request.requestID] = (request, work)
        self.sessionQueue.asyncAfter(deadline: .now() + retryDelay, execute: work)
      } else {
        retry()
      }
    }
  }
}

// MARK: - Connection reset

private extension HTTPRouter {
  /// Whether a request that `HTTPSession.resetConnections()` interrupts is always sent again
  ///
  /// True for the requests that keep a subscription and its presence going. Each can be repeated without effect, and
  /// the loop it belongs to stops if it fails.
  var continuesAfterConnectionReset: Bool {
    if self is SubscribeRouter { return true }
    if let presenceRouter = self as? PresenceRouter, case .heartbeat = presenceRouter.endpoint { return true }
    return false
  }
}

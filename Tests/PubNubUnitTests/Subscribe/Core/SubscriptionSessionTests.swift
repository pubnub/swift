//
//  SubscriptionSessionTests.swift
//
//  PubNub Real-time Cloud-Hosted Push API and Push Notification Client Frameworks
//  Copyright © 2023 PubNub Inc.
//  https://www.pubnub.com/
//  https://www.pubnub.com/terms
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
//  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
//  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
//  AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
//  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
//  OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
//  THE SOFTWARE.
//

import XCTest

@testable import PubNubSDK

class SubscriptionSessionTests: XCTestCase {
  let config = PubNubConfiguration(publishKey: "FakeTestString", subscribeKey: "FakeTestString", userId: UUID().uuidString)
  let testChannel = "TestChannel"

  func testSubscriptionSession_PreviousTimetokenResponse() throws {
    let messageExpect = XCTestExpectation(description: "Message Event")
    let statusExpect = XCTestExpectation(description: "Status Event")
    let mockResponses = ["subscription_handshake_success", "subscription_message_success", "cancelled"]
    let pubnub = PubNub(configuration: config)
    let subscriptionSession = try mockSubscriptionSession(with: mockResponses, and: config)
    let listener = SubscriptionListener()

    listener.didReceiveMessage = { _ in
      XCTAssertEqual(
        subscriptionSession.previousTokenResponse,
        SubscribeCursor(timetoken: 15614817397807903, region: 2)
      )
      subscriptionSession.unsubscribeAll()
      messageExpect.fulfill()
    }
    listener.didReceiveStatus = { status in
      if let status = try? status.get(), status == .connected {
        XCTAssertEqual(
          subscriptionSession.previousTokenResponse,
          SubscribeCursor(timetoken: 16873352451141050, region: 42)
        )
        statusExpect.fulfill()
      }
    }

    subscriptionSession.add(listener)
    subscriptionSession.subscribe(to: [pubnub.channel(testChannel).subscription()])

    XCTAssertEqual(subscriptionSession.subscribedChannels, [testChannel])

    defer { listener.cancel() }
    wait(for: [messageExpect, statusExpect], timeout: 1.0)
  }

  func testSubscriptionSession_PreviousTimetokenResponseOnError() throws {
    let statusExpect = XCTestExpectation(description: "Status Event")
    statusExpect.assertForOverFulfill = true
    statusExpect.expectedFulfillmentCount = 2

    let mockResponses = ["badURL", "cancelled"]
    let subscriptionSession = try mockSubscriptionSession(with: mockResponses, and: config)
    let listener = SubscriptionListener()
    let pubnub = PubNub(configuration: config)

    listener.didReceiveStatus = { [unowned subscriptionSession] status in
      if case .failure = status {
        XCTAssertNil(subscriptionSession.previousTokenResponse)
        statusExpect.fulfill()
      }
      if case .success(let newStatus) = status {
        if newStatus == .connectionError(PubNubError(.invalidURL)) {
          XCTAssertNil(subscriptionSession.previousTokenResponse)
          statusExpect.fulfill()
        }
      }
    }

    subscriptionSession.add(listener)
    subscriptionSession.subscribe(to: [pubnub.channel(testChannel).subscription()], at: .init(timetoken: 123456, region: 1))

    XCTAssertEqual(subscriptionSession.subscribedChannels, [testChannel])

    defer { listener.cancel() }
    wait(for: [statusExpect], timeout: 1.0)
  }

  // MARK: - Hand-out of messages and statuses

  func test_Release_OnOtherThreadWhileFilterRuns_Unsubscribes() throws {
    let filterExpect = expectation(description: "Filter has run")
    let pubnub = try makeClientReceivingMessages()
    var subscription: Subscription?

    subscription = pubnub.channel(testChannel).subscription(options: FilterOption { _ in
      self.runOnOtherThread { subscription = nil }
      filterExpect.fulfill()
      return true
    })
    pubnub.subscribe(to: ["OtherChannel"])
    subscription?.subscribe()
    wait(for: [filterExpect], timeout: 1.0)

    XCTAssertEqual(pubnub.subscribedChannels, ["OtherChannel"])
  }

  func test_Release_InFilterItself_Unsubscribes() throws {
    let filterExpect = expectation(description: "Filter has run")
    let pubnub = try makeClientReceivingMessages()
    var subscription: Subscription?

    subscription = pubnub.channel(testChannel).subscription(options: FilterOption { _ in
      subscription = nil
      filterExpect.fulfill()
      return true
    })
    pubnub.subscribe(to: ["OtherChannel"])
    subscription?.subscribe()
    wait(for: [filterExpect], timeout: 1.0)

    XCTAssertEqual(pubnub.subscribedChannels, ["OtherChannel"])
  }

  func test_Release_OfSubscriptionSetWhileItsFilterRuns_Unsubscribes() throws {
    let filterExpect = expectation(description: "Filter of the set has run")
    let pubnub = try makeClientReceivingMessages()
    var subscriptionSet: SubscriptionSet?

    subscriptionSet = pubnub.subscription(targets: [], options: FilterOption { _ in
      self.runOnOtherThread { subscriptionSet = nil }
      filterExpect.fulfill()
      return true
    })
    // Has no filter, so that the one above runs only when the set itself gets the message
    subscriptionSet?.add(subscription: pubnub.channel(testChannel).subscription())
    pubnub.subscribe(to: ["OtherChannel"])
    subscriptionSet?.subscribe()
    wait(for: [filterExpect], timeout: 1.0)

    XCTAssertEqual(pubnub.subscribedChannels, ["OtherChannel"])
  }

  func test_Release_OfSubscriptionRemovedFromSetWhileFilterRuns_Unsubscribes() throws {
    let filterExpect = expectation(description: "Filter has run")
    let pubnub = try makeClientReceivingMessages()
    let subscriptionSet = pubnub.subscription(targets: [pubnub.channel("OtherChannel")])
    var member: Subscription?

    member = pubnub.channel(testChannel).subscription(options: FilterOption { _ in
      self.runOnOtherThread {
        member.map { subscriptionSet.remove(subscription: $0) }
        member = nil
      }
      filterExpect.fulfill()
      return true
    })
    member.map { subscriptionSet.add(subscription: $0) }
    subscriptionSet.subscribe()
    wait(for: [filterExpect], timeout: 1.0)

    XCTAssertEqual(pubnub.subscribedChannels, ["OtherChannel"])
  }

  func test_Release_OfListenerWithSubscriptionWhileItGetsMessage_Unsubscribes() throws {
    let messageExpect = expectation(description: "Listener has got the message")
    let pubnub = try makeClientReceivingMessages()
    var listener: MockListenerWithSubscription?

    listener = MockListenerWithSubscription(pubnub.channel(testChannel).subscription())
    listener?.onEmitMessagesCalled = { _ in
      self.runOnOtherThread { listener = nil }
      messageExpect.fulfill()
    }
    listener.map { pubnub.add($0) }
    pubnub.subscribe(to: ["OtherChannel"])
    listener?.subscription.subscribe()
    wait(for: [messageExpect], timeout: 1.0)

    XCTAssertEqual(pubnub.subscribedChannels, ["OtherChannel"])
  }

  func test_Release_OfListenerWithSubscriptionWhileItGetsStatus_Unsubscribes() throws {
    let statusExpect = expectation(description: "Listener has got the status")
    let pubnub = try makeClientReceivingMessages()
    var listener: MockListenerWithSubscription?

    listener = MockListenerWithSubscription(pubnub.channel(testChannel).subscription())
    listener?.onEmitSubscribeEventCalled = { _ in
      self.runOnOtherThread { listener = nil }
      statusExpect.fulfill()
    }
    listener.map { pubnub.add($0) }
    pubnub.subscribe(to: ["OtherChannel"])
    listener?.subscription.subscribe()
    wait(for: [statusExpect], timeout: 1.0)

    XCTAssertEqual(pubnub.subscribedChannels, ["OtherChannel"])
  }

  func test_Release_WhileAnotherThreadSubscribes_LeavesOnlyOtherChannels() throws {
    let filterExpect = expectation(description: "Filter has run")
    let subscribeExpect = expectation(description: "Other thread has subscribed")
    let pubnub = try makeClientReceivingMessages()
    var subscription: Subscription?

    subscription = pubnub.channel(testChannel).subscription(options: FilterOption { _ in
      let hasSubscribed = DispatchSemaphore(value: 0)
      Thread.detachNewThread {
        pubnub.subscribe(to: ["NewChannel"])
        hasSubscribed.signal()
        subscribeExpect.fulfill()
      }
      // Ends early unless that thread has to wait for the hand-out, and then it holds its own locks during the release
      _ = hasSubscribed.wait(timeout: .now() + 0.5)
      self.runOnOtherThread { subscription = nil }
      filterExpect.fulfill()
      return true
    })
    pubnub.subscribe(to: ["OtherChannel"])
    subscription?.subscribe()
    wait(for: [filterExpect, subscribeExpect], timeout: 2.0)

    XCTAssertEqual(pubnub.subscribedChannels.sorted(), ["NewChannel", "OtherChannel"])
  }

  func test_Release_WhileFilterRuns_NextSubscribeRequestHasOnlyOtherChannels() throws {
    let requestExpect = expectation(description: "Subscribe request after the release")
    requestExpect.assertForOverFulfill = false
    var subscription: Subscription?
    var hasReleased = false
    var requestsAfterRelease = [[String]]()

    let pubnub = try makeClientReceivingMessages { channels in
      if hasReleased {
        requestsAfterRelease.append(channels)
        requestExpect.fulfill()
      }
    }
    subscription = pubnub.channel(testChannel).subscription(options: FilterOption { _ in
      self.runOnOtherThread { subscription = nil }
      hasReleased = true
      return true
    })
    pubnub.subscribe(to: ["OtherChannel"])
    subscription?.subscribe()
    wait(for: [requestExpect], timeout: 1.0)

    XCTAssertEqual(requestsAfterRelease, [["OtherChannel"]])
  }

  func test_Unsubscribe_InFilter_ReleasesChannel() throws {
    let filterExpect = expectation(description: "Filter has run")
    let pubnub = try makeClientReceivingMessages()
    var subscription: Subscription?

    subscription = pubnub.channel(testChannel).subscription(options: FilterOption { _ in
      subscription?.unsubscribe()
      filterExpect.fulfill()
      return true
    })
    pubnub.subscribe(to: ["OtherChannel"])
    subscription?.subscribe()
    wait(for: [filterExpect], timeout: 1.0)

    XCTAssertEqual(pubnub.subscribedChannels, ["OtherChannel"])
    // The filter holds the subscription, which holds the filter
    subscription = nil
  }

  func test_Subscribe_InFilter_AddsChannel() throws {
    let filterExpect = expectation(description: "Filter has run")
    let pubnub = try makeClientReceivingMessages()
    let subscription = pubnub.channel(testChannel).subscription(options: FilterOption { _ in
      pubnub.subscribe(to: ["OtherChannel"])
      filterExpect.fulfill()
      return true
    })

    subscription.subscribe()
    wait(for: [filterExpect], timeout: 1.0)

    XCTAssertEqual(pubnub.subscribedChannels.sorted(), ["OtherChannel", testChannel])
  }

  func test_Subscribe_InListenerThatGetsStatus_AddsChannel() throws {
    let statusExpect = expectation(description: "Listener has got the status")
    statusExpect.assertForOverFulfill = false
    let pubnub = try makeClientReceivingMessages()
    let listener = MockListener()

    listener.onEmitSubscribeEventCalled = { _ in
      pubnub.subscribe(to: ["OtherChannel"])
      statusExpect.fulfill()
    }
    pubnub.add(listener)
    pubnub.subscribe(to: [testChannel])
    wait(for: [statusExpect], timeout: 1.0)

    XCTAssertEqual(pubnub.subscribedChannels.sorted(), ["OtherChannel", testChannel])
  }

  func test_Subscribe_InListenerThatGetsErrorOfHandshake_AddsChannel() throws {
    let errorExpect = expectation(description: "Listener has got the error")
    let subscriptionSession = try mockSubscriptionSession(with: ["badURL", "cancelled"], and: config)
    let pubnub = PubNub(configuration: config)
    let listener = MockListener()

    listener.onEmitSubscribeEventCalled = { [unowned subscriptionSession] event in
      if case .errorReceived = event {
        subscriptionSession.subscribe(to: [pubnub.channel("OtherChannel").subscription()])
        errorExpect.fulfill()
      }
    }
    subscriptionSession.add(listener)
    subscriptionSession.subscribe(to: [pubnub.channel(testChannel).subscription()])
    wait(for: [errorExpect], timeout: 1.0)

    XCTAssertEqual(subscriptionSession.subscribedChannels.sorted(), ["OtherChannel", testChannel])
  }

  func test_Disconnect_InListenerThatGetsError_IsReportedAfterTheMessages() throws {
    let disconnectExpect = expectation(description: "Listener has got the last status")
    // For this many messages at once, the client reports an error first
    let pubnub = try makeClientReceivingMessages(count: 100)
    let listener = MockListener()
    var received = [String]()

    listener.onEmitMessagesCalled = { received.append("\($0.count) messages") }
    listener.onEmitSubscribeEventCalled = { event in
      switch event {
      case .errorReceived:
        received.append("error")
        pubnub.disconnect()
      case let .connectionChanged(status):
        received.append("\(status)")
        if status == .disconnected { disconnectExpect.fulfill() }
      }
    }
    pubnub.add(listener)
    pubnub.subscribe(to: [testChannel])
    wait(for: [disconnectExpect], timeout: 1.0)

    XCTAssertEqual(received, ["connected", "error", "100 messages", "disconnected"])
  }

  func test_Subscribe_AfterMessagesHaveArrived_ReceivesNoneOfThem() throws {
    let messagesExpect = expectation(description: "Messages have been handed out")
    let pubnub = try makeClientReceivingMessages(count: 100)
    let lateSubscription = pubnub.channel(testChannel).subscription()
    let listener = MockListener()
    var receivedByLate = 0

    lateSubscription.onMessage = { _ in receivedByLate += 1 }
    listener.onEmitSubscribeEventCalled = { event in
      // The client reports this for many messages at once, before it hands them out
      if case .errorReceived = event { lateSubscription.subscribe() }
    }
    listener.onEmitMessagesCalled = { _ in
      // By the second step, the callbacks of every other subscription have run
      DispatchQueue.main.async { DispatchQueue.main.async { messagesExpect.fulfill() } }
    }
    pubnub.add(listener)
    pubnub.subscribe(to: [testChannel])
    wait(for: [messagesExpect], timeout: 1.0)

    XCTAssertEqual(receivedByLate, 0)
  }

  func test_StatusesAndMessages_AreReportedInOrder() throws {
    let disconnectExpect = expectation(description: "Listener has got the last status")
    let listener = MockListener()
    var pubnub: PubNub?
    var requestCount = 0
    var received = [String]()

    pubnub = try makeClientReceivingMessages { _ in
      requestCount += 1
      // The client makes its third request when the message has arrived
      if requestCount == 3 { pubnub?.disconnect() }
    }
    listener.onEmitMessagesCalled = { received.append("\($0.count) messages") }
    listener.onEmitSubscribeEventCalled = { event in
      guard case let .connectionChanged(status) = event else {
        return XCTFail("Unexpected event \(event)")
      }
      received.append("\(status)")
      if status == .disconnected { disconnectExpect.fulfill() }
    }
    pubnub?.add(listener)
    pubnub?.subscribe(to: [testChannel])
    wait(for: [disconnectExpect], timeout: 1.0)

    XCTAssertEqual(received, ["connected", "1 messages", "disconnected"])
    // The session of the client holds the closure above, which holds the client
    pubnub = nil
  }

  func test_Filter_ByDefault_RunsOnMainThread() throws {
    let filterExpect = expectation(description: "Filter has run")
    let pubnub = try makeClientReceivingMessages()
    let subscription = pubnub.channel(testChannel).subscription(options: FilterOption { _ in
      XCTAssertTrue(Thread.isMainThread)
      filterExpect.fulfill()
      return true
    })

    runOnOtherThread { subscription.subscribe() }

    wait(for: [filterExpect], timeout: 1.0)
  }

  func test_Release_WhileNothingIsHandedOut_UnsubscribesAtOnce() throws {
    let messageExpect = expectation(description: "Subscription has got the message")
    let pubnub = try makeClientReceivingMessages()
    var subscription: Subscription? = pubnub.channel(testChannel).subscription()

    subscription?.onMessage = { _ in messageExpect.fulfill() }
    subscription?.subscribe()
    wait(for: [messageExpect], timeout: 1.0)
    XCTAssertEqual(pubnub.subscribedChannels, [testChannel])

    subscription = nil

    XCTAssertEqual(pubnub.subscribedChannels, [])
  }

  func test_Release_OfListenerBeforeItGetsStatus_UnsubscribesAtOnce() throws {
    let pubnub = try makeClientReceivingMessages()
    var listener: MockListenerWithSubscription? = .init(pubnub.channel(testChannel).subscription())

    listener.map { pubnub.add($0) }
    pubnub.subscribe(to: ["OtherChannel"])
    listener?.subscription.subscribe()
    // Its status waits to be handed out
    pubnub.disconnect()

    listener = nil

    XCTAssertEqual(pubnub.subscribedChannels, ["OtherChannel"])
  }

  // MARK: - Overlapping Subscriptions

  func testSubscriptionSession_UnsubscribeRetainsNameHeldByAnotherSubscription() throws {
    let mockResponses = ["subscription_handshake_success", "cancelled"]
    let subscriptionSession = try mockSubscriptionSession(with: mockResponses, and: config)
    let pubnub = PubNub(configuration: config)

    let firstSubscription = pubnub.channel(testChannel).subscription()
    let secondSubscription = pubnub.channel(testChannel).subscription()

    subscriptionSession.subscribe(to: [firstSubscription, secondSubscription])
    XCTAssertEqual(subscriptionSession.subscribedChannels, [testChannel])

    // The second subscription still holds the name, so it must stay in the Subscribe loop
    subscriptionSession.internalUnsubscribe(from: [firstSubscription])
    XCTAssertEqual(subscriptionSession.subscribedChannels, [testChannel])

    // With the last subscription holding it gone, the name leaves the Subscribe loop
    subscriptionSession.internalUnsubscribe(from: [secondSubscription])
    XCTAssertTrue(subscriptionSession.subscribedChannels.isEmpty)
  }

  func testSubscriptionSession_UnsubscribeChannelRetainsSameNamedChannelGroup() throws {
    let mockResponses = ["subscription_handshake_success", "cancelled"]
    let subscriptionSession = try mockSubscriptionSession(with: mockResponses, and: config)
    let pubnub = PubNub(configuration: config)

    // A channel and a channel group sharing a name occupy different lists in the Subscribe loop
    let channelSubscription = pubnub.channel(testChannel).subscription()
    let groupSubscription = pubnub.channelGroup(testChannel).subscription()

    subscriptionSession.subscribe(to: [channelSubscription], and: [groupSubscription])
    XCTAssertEqual(subscriptionSession.subscribedChannels, [testChannel])
    XCTAssertEqual(subscriptionSession.subscribedChannelGroups, [testChannel])

    subscriptionSession.internalUnsubscribe(from: [channelSubscription])
    XCTAssertTrue(subscriptionSession.subscribedChannels.isEmpty)
    XCTAssertEqual(subscriptionSession.subscribedChannelGroups, [testChannel])
  }

  func testSubscriptionSession_UnsubscribeBatchReleasesNameSharedWithinTheBatch() throws {
    let mockResponses = ["subscription_handshake_success", "cancelled"]
    let subscriptionSession = try mockSubscriptionSession(with: mockResponses, and: config)
    let pubnub = PubNub(configuration: config)

    let channelSubscription = pubnub.channel(testChannel).subscription()
    let dataSyncSubscription = pubnub.dataSyncChannel(testChannel).subscription()

    subscriptionSession.subscribe(to: [channelSubscription, dataSyncSubscription])
    XCTAssertEqual(subscriptionSession.subscribedChannels, [testChannel])

    subscriptionSession.internalUnsubscribe(from: [channelSubscription, dataSyncSubscription])
    XCTAssertTrue(subscriptionSession.subscribedChannels.isEmpty)
  }

  func testSubscriptionSession_UnsubscribeRetainsNameHeldBySubscriptionSet() throws {
    let mockResponses = ["subscription_handshake_success", "cancelled"]
    let subscriptionSession = try mockSubscriptionSession(with: mockResponses, and: config)
    let pubnub = PubNub(configuration: config)

    let standaloneSubscription = pubnub.channel(testChannel).subscription()
    let subscriptionSet = pubnub.subscription(targets: [pubnub.channel(testChannel)])

    subscriptionSession.subscribe(to: [standaloneSubscription])
    subscriptionSession.registerAdapter(subscriptionSet.adapter)
    XCTAssertEqual(subscriptionSession.subscribedChannels, [testChannel])

    // The set's topology covers both lists, and it still holds the name
    subscriptionSession.internalUnsubscribe(from: [standaloneSubscription])
    XCTAssertEqual(subscriptionSession.subscribedChannels, [testChannel])
  }

  func testLegacySubscriptionSession_ReportsSubscriptionChangedOnlyWhileConnected() throws {
    let legacyConfig = PubNubConfiguration(
      publishKey: "FakeTestString",
      subscribeKey: "FakeTestString",
      userId: UUID().uuidString,
      enableEventEngine: false
    )

    let mockResponses = ["subscription_handshake_success", "cancelled"]
    let subscriptionSession = try mockSubscriptionSession(with: mockResponses, and: legacyConfig)
    let pubnub = PubNub(configuration: legacyConfig)
    let listener = SubscriptionListener()
    let otherChannel = "OtherChannel"

    let statusExpect = XCTestExpectation(description: "Status Events")
    statusExpect.assertForOverFulfill = false
    statusExpect.expectedFulfillmentCount = 3

    var statuses = [ConnectionStatus]()
    var hasDisconnected = false

    listener.didReceiveStatus = { [unowned subscriptionSession] status in
      guard let newStatus = try? status.get(), !hasDisconnected else {
        return
      }

      statuses.append(newStatus)
      statusExpect.fulfill()

      switch newStatus {
      case .connected:
        subscriptionSession.subscribe(to: [pubnub.channel(otherChannel).subscription()])
      case .subscriptionChanged:
        subscriptionSession.unsubscribeAll()
      case .disconnected:
        hasDisconnected = true
      default:
        break
      }
    }

    subscriptionSession.add(listener)
    subscriptionSession.subscribe(to: [pubnub.channel(testChannel).subscription()])

    defer { listener.cancel() }
    wait(for: [statusExpect], timeout: 1.0)

    // Lets the requests cancelled by `unsubscribeAll()` unwind while the mock session is still alive
    let settleExpect = XCTestExpectation(description: "Cancelled Requests Settled")
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { settleExpect.fulfill() }
    wait(for: [settleExpect], timeout: 1.0)

    XCTAssertEqual(statuses, [
      .connected,
      .subscriptionChanged(channels: [testChannel, otherChannel], groups: []),
      .disconnected
    ])
  }
}

fileprivate extension SubscriptionSessionTests {
  func mockSubscriptionSession(
    with responses: [String],
    and configuration: PubNubConfiguration
  ) throws -> SubscriptionSession {
    let dependencyContainer = DependencyContainer(configuration: configuration)
    let mockURLSession = try MockURLSession.mockSession(for: responses).session

    return dependencyContainer.register(
      value: mockURLSession,
      forKey: HTTPSubscribeSessionDependencyKey.self
    ).subscriptionSession
  }
}

// A listener that keeps a subscription, as a listener class of an app can
private final class MockListenerWithSubscription: MockListener {
  let subscription: Subscription

  init(_ subscription: Subscription) {
    self.subscription = subscription
    super.init()
  }
}

fileprivate extension SubscriptionSessionTests {
  // Creates a client whose handshake succeeds, and whose next subscribe request gets messages on `testChannel`.
  // Later requests stay open. Each subscribe request is reported with its channels.
  func makeClientReceivingMessages(
    count: Int = 1,
    onSubscribeRequest: @escaping ([String]) -> Void = { _ in }
  ) throws -> PubNub {
    let messages = (1...count).map {
      #"{"a":"1","f":0,"i":"publisher","p":{"t":"150","r":1},"k":"demo","c":"\#(testChannel)","d":"Message \#($0)"}"#
    }
    let responses = [
      "0": #"{"t":{"t":"100","r":1},"m":[]}"#,
      "100": #"{"t":{"t":"200","r":1},"m":[\#(messages.joined(separator: ","))]}"#
    ]
    let (session, urlSession) = try MockURLSession.mockSession(for: [])

    // A request without an answer stays open
    urlSession.responseForDataTask = { task, _ in
      guard
        let url = task.mockRequest.url, url.path.hasPrefix("/v2/subscribe"),
        let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
      else {
        return nil
      }
      onSubscribeRequest(url.pathComponents[4].components(separatedBy: ",").sorted())

      guard let body = responses[queryItems.first { $0.name == "tt" }?.value ?? "0"] else {
        return nil
      }
      task.mockResponse = HTTPURLResponse(url: url, statusCode: 200)
      task.mockData = Data(body.utf8)
      return task
    }

    let container = DependencyContainer(configuration: TestPubNubFactory.makeConfig())
    container.register(value: session, forKey: HTTPSubscribeSessionDependencyKey.self)
    container.register(value: session, forKey: HTTPPresenceSessionDependencyKey.self)
    return PubNub(container: container)
  }

  // Runs the closure on another thread and returns once it has ended
  func runOnOtherThread(_ closure: @escaping () -> Void) {
    let hasEnded = DispatchSemaphore(value: 0)
    Thread.detachNewThread {
      closure()
      hasEnded.signal()
    }
    XCTAssertEqual(hasEnded.wait(timeout: .now() + 1.0), .success)
  }
}

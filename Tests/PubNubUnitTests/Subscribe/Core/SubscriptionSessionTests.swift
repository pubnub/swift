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
    subscriptionSession.add(subscriptionSet.adapter)
    XCTAssertEqual(subscriptionSession.subscribedChannels, [testChannel])

    // The set's topology covers both lists, and it still holds the name
    subscriptionSession.internalUnsubscribe(from: [standaloneSubscription])
    XCTAssertEqual(subscriptionSession.subscribedChannels, [testChannel])
  }

  func test_Unsubscribe_OfSubscriptionSet_ReleasesItsChannels() {
    let pubnub = makeClientWithUnansweredRequests()
    let subscriptionSet = pubnub.subscription(targets: [pubnub.channel(testChannel), pubnub.channel("OtherChannel")])
    subscriptionSet.subscribe()
    XCTAssertEqual(pubnub.subscribedChannels.sorted(), ["OtherChannel", testChannel])

    subscriptionSet.unsubscribe()

    XCTAssertEqual(pubnub.subscribedChannels, [])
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

  // MARK: - Unsubscribe All

  func test_UnsubscribeAll_WithNewSubscriptionToSameChannel_DeliversOnlyToNewSubscription() {
    let pubnub = makeClientWithUnansweredRequests()
    let oldSubscription = pubnub.channel(testChannel).subscription()
    let newSubscription = pubnub.channel(testChannel).subscription()
    var receivedByOld = [String?]()
    var receivedByNew = [String?]()

    oldSubscription.onMessage = { receivedByOld.append($0.payload.stringOptional) }
    newSubscription.onMessage = { receivedByNew.append($0.payload.stringOptional) }
    oldSubscription.subscribe()
    deliver(mockMessagePayload(channel: testChannel, message: "before"), to: pubnub)

    pubnub.unsubscribeAll()
    newSubscription.subscribe()
    deliver(mockMessagePayload(channel: testChannel, message: "after"), to: pubnub)

    XCTAssertEqual(receivedByOld, ["before"])
    XCTAssertEqual(receivedByNew, ["after"])
  }

  func test_UnsubscribeAll_WithoutEventEngine_DeliversOnlyToNewSubscription() {
    let pubnub = makeClientWithUnansweredRequests(enableEventEngine: false)
    let oldSubscription = pubnub.channel(testChannel).subscription()
    let newSubscription = pubnub.channel(testChannel).subscription()
    var receivedByOld = 0
    var receivedByNew = 0

    oldSubscription.onMessage = { _ in receivedByOld += 1 }
    newSubscription.onMessage = { _ in receivedByNew += 1 }
    oldSubscription.subscribe()

    pubnub.unsubscribeAll()
    newSubscription.subscribe()
    deliver(mockMessagePayload(channel: testChannel), to: pubnub)

    XCTAssertEqual(receivedByOld, 0)
    XCTAssertEqual(receivedByNew, 1)
  }

  func test_UnsubscribeAll_WithOldSubscriptionSet_DeliversOnlyToNewSubscription() {
    let pubnub = makeClientWithUnansweredRequests()
    let oldSet = pubnub.subscription(targets: [pubnub.channel(testChannel), pubnub.channel("OtherChannel")])
    let newSubscription = pubnub.channel(testChannel).subscription()
    var receivedByOld = 0
    var receivedByNew = 0

    oldSet.onMessage = { _ in receivedByOld += 1 }
    newSubscription.onMessage = { _ in receivedByNew += 1 }
    oldSet.subscribe()

    pubnub.unsubscribeAll()
    newSubscription.subscribe()
    deliver(mockMessagePayload(channel: testChannel), to: pubnub)

    XCTAssertEqual(receivedByOld, 0)
    XCTAssertEqual(receivedByNew, 1)
  }

  func test_UnsubscribeAll_WithChannelGroup_DeliversOnlyToNewSubscription() {
    let pubnub = makeClientWithUnansweredRequests()
    let oldSubscription = pubnub.channelGroup("TestGroup").subscription()
    let newSubscription = pubnub.channelGroup("TestGroup").subscription()
    var receivedByOld = 0
    var receivedByNew = 0

    oldSubscription.onMessage = { _ in receivedByOld += 1 }
    newSubscription.onMessage = { _ in receivedByNew += 1 }
    oldSubscription.subscribe()

    pubnub.unsubscribeAll()
    newSubscription.subscribe()
    deliver(generateMessage(with: .message, subscription: "TestGroup", channel: testChannel, payload: "Message"), to: pubnub)

    XCTAssertEqual(receivedByOld, 0)
    XCTAssertEqual(receivedByNew, 1)
  }

  func test_UnsubscribeAll_WithPresence_DeliversPresenceOnlyToNewSubscription() {
    let pubnub = makeClientWithUnansweredRequests()
    let oldSubscription = pubnub.channel(testChannel).subscription(options: ReceivePresenceEvents())
    let newSubscription = pubnub.channel(testChannel).subscription(options: ReceivePresenceEvents())
    var receivedByOld = 0
    var receivedByNew = 0

    oldSubscription.onPresence = { _ in receivedByOld += 1 }
    newSubscription.onPresence = { _ in receivedByNew += 1 }
    oldSubscription.subscribe()

    pubnub.unsubscribeAll()
    newSubscription.subscribe()
    deliver(mockPresenceChangePayload(channel: testChannel), to: pubnub)

    XCTAssertEqual(receivedByOld, 0)
    XCTAssertEqual(receivedByNew, 1)
  }

  func test_UnsubscribeAll_ThenClientSubscribes_DeliversOnlyToClient() {
    let pubnub = makeClientWithUnansweredRequests()
    let oldSubscription = pubnub.channel(testChannel).subscription()
    var receivedByOld = 0
    var receivedByClient = 0

    oldSubscription.onMessage = { _ in receivedByOld += 1 }
    pubnub.onMessage = { _ in receivedByClient += 1 }
    oldSubscription.subscribe()

    pubnub.unsubscribeAll()
    pubnub.subscribe(to: [testChannel])
    deliver(mockMessagePayload(channel: testChannel), to: pubnub)

    XCTAssertEqual(receivedByOld, 0)
    XCTAssertEqual(receivedByClient, 1)
  }

  func test_UnsubscribeAll_ThenOldSubscriptionIsCloned_DeliversOnlyToNewSubscription() {
    let pubnub = makeClientWithUnansweredRequests()
    let oldSubscription = pubnub.channel(testChannel).subscription()
    let newSubscription = pubnub.channel(testChannel).subscription()
    var receivedByClone = 0
    var receivedByNew = 0

    newSubscription.onMessage = { _ in receivedByNew += 1 }
    oldSubscription.subscribe()

    pubnub.unsubscribeAll()
    let clone = oldSubscription.clone()
    clone.onMessage = { _ in receivedByClone += 1 }
    newSubscription.subscribe()
    deliver(mockMessagePayload(channel: testChannel), to: pubnub)

    XCTAssertEqual(receivedByClone, 0)
    XCTAssertEqual(receivedByNew, 1)
  }

  func test_UnsubscribeAll_ThenOldSubscriptionSetIsCloned_DeliversOnlyToNewSubscription() {
    let pubnub = makeClientWithUnansweredRequests()
    let oldSet = pubnub.subscription(targets: [pubnub.channel(testChannel), pubnub.channel("OtherChannel")])
    let newSubscription = pubnub.channel(testChannel).subscription()
    var receivedByClone = 0
    var receivedByNew = 0

    newSubscription.onMessage = { _ in receivedByNew += 1 }
    oldSet.subscribe()

    pubnub.unsubscribeAll()
    let clone = oldSet.clone()
    clone.onMessage = { _ in receivedByClone += 1 }
    newSubscription.subscribe()
    deliver(mockMessagePayload(channel: testChannel), to: pubnub)

    XCTAssertEqual(receivedByClone, 0)
    XCTAssertEqual(receivedByNew, 1)
  }

  func test_UnsubscribeAll_InSeveralRoundsWithNewSubscriptions_DeliversEachMessageOnce() {
    let pubnub = makeClientWithUnansweredRequests()
    var subscriptions = [Subscription]()
    var received = [String?]()

    for message in ["first", "second", "third"] {
      let subscription = pubnub.channel(testChannel).subscription()
      subscription.onMessage = { received.append($0.payload.stringOptional) }
      subscriptions.append(subscription)

      pubnub.unsubscribeAll()
      subscription.subscribe()
      deliver(mockMessagePayload(channel: testChannel, message: message), to: pubnub)
    }

    XCTAssertEqual(received, ["first", "second", "third"])
  }

  func test_UnsubscribeAll_ThenNewSubscriptionUnsubscribes_ReleasesChannel() {
    let pubnub = makeClientWithUnansweredRequests()
    let oldSubscription = pubnub.channel(testChannel).subscription()
    let newSubscription = pubnub.channel(testChannel).subscription()

    oldSubscription.subscribe()
    pubnub.unsubscribeAll()
    newSubscription.subscribe()
    XCTAssertEqual(pubnub.subscribedChannels, [testChannel])

    newSubscription.unsubscribe()
    XCTAssertEqual(pubnub.subscribedChannels, [])
  }

  func test_UnsubscribeAll_ThenClientSubscribesAndUnsubscribes_ReleasesChannel() {
    let pubnub = makeClientWithUnansweredRequests()
    let oldSubscription = pubnub.channel(testChannel).subscription()

    oldSubscription.subscribe()
    pubnub.unsubscribeAll()
    pubnub.subscribe(to: [testChannel])
    XCTAssertEqual(pubnub.subscribedChannels, [testChannel])

    pubnub.unsubscribe(from: [testChannel])
    XCTAssertEqual(pubnub.subscribedChannels, [])
  }

  func test_UnsubscribeAll_AfterClientSubscribed_NewSubscriptionReleasesChannel() {
    let pubnub = makeClientWithUnansweredRequests()
    let newSubscription = pubnub.channel(testChannel).subscription()

    pubnub.subscribe(to: [testChannel])
    pubnub.unsubscribeAll()
    newSubscription.subscribe()
    XCTAssertEqual(pubnub.subscribedChannels, [testChannel])

    newSubscription.unsubscribe()
    XCTAssertEqual(pubnub.subscribedChannels, [])
  }

  func test_UnsubscribeAll_ThenOldSubscriptionSubscribesAgain_DeliversOnce() {
    let pubnub = makeClientWithUnansweredRequests()
    let subscription = pubnub.channel(testChannel).subscription()
    var received = 0

    subscription.onMessage = { _ in received += 1 }
    subscription.subscribe()

    pubnub.unsubscribeAll()
    subscription.subscribe()
    deliver(mockMessagePayload(channel: testChannel), to: pubnub)

    XCTAssertEqual(received, 1)
  }

  func test_UnsubscribeAll_ThenOldSubscriptionSetSubscribesAgain_DeliversOnce() {
    let pubnub = makeClientWithUnansweredRequests()
    let subscriptionSet = pubnub.subscription(targets: [pubnub.channel(testChannel), pubnub.channel("OtherChannel")])
    var received = 0

    subscriptionSet.onMessage = { _ in received += 1 }
    subscriptionSet.subscribe()

    pubnub.unsubscribeAll()
    subscriptionSet.subscribe()
    deliver(mockMessagePayload(channel: testChannel), to: pubnub)

    XCTAssertEqual(received, 1)
  }

  func test_UnsubscribeAll_ThenOldSubscriptionUnsubscribes_KeepsChannelOfNewSubscription() {
    let pubnub = makeClientWithUnansweredRequests()
    let oldSubscription = pubnub.channel(testChannel).subscription()
    let newSubscription = pubnub.channel(testChannel).subscription()
    var receivedByNew = 0

    newSubscription.onMessage = { _ in receivedByNew += 1 }
    oldSubscription.subscribe()

    pubnub.unsubscribeAll()
    newSubscription.subscribe()
    oldSubscription.unsubscribe()
    deliver(mockMessagePayload(channel: testChannel), to: pubnub)

    XCTAssertEqual(pubnub.subscribedChannels, [testChannel])
    XCTAssertEqual(receivedByNew, 1)
  }

  func test_UnsubscribeAll_WithEventListenersOnClient_KeepsDeliveringToThem() {
    let pubnub = makeClientWithUnansweredRequests()
    let legacyListener = SubscriptionListener()
    let eventListener = EventListener()
    var received = [String]()

    legacyListener.didReceiveMessage = { _ in received.append("legacy listener") }
    eventListener.onMessage = { _ in received.append("event listener") }
    pubnub.onMessage = { _ in received.append("client") }
    pubnub.add(legacyListener)
    pubnub.addEventListener(eventListener)
    pubnub.subscribe(to: [testChannel])

    pubnub.unsubscribeAll()
    pubnub.subscribe(to: [testChannel])
    deliver(mockMessagePayload(channel: testChannel), to: pubnub)

    XCTAssertEqual(received.sorted(), ["client", "event listener", "legacy listener"])
  }

  func test_UnsubscribeAll_WithStatusListenersOnClient_KeepsReportingToThem() {
    let pubnub = makeClientWithUnansweredRequests()
    var reportedToListener = [ConnectionStatus]()
    var reportedToClient = [ConnectionStatus]()
    let statusListener = StatusListener(onConnectionStateChange: { reportedToListener.append($0) })

    pubnub.onConnectionStateChange = { reportedToClient.append($0) }
    pubnub.addStatusListener(statusListener)
    pubnub.subscribe(to: [testChannel])

    pubnub.unsubscribeAll()
    pubnub.subscription.notify { $0.emit(subscribe: .connectionChanged(.connected)) }
    waitForMainQueue()

    XCTAssertEqual(reportedToClient, [.disconnected, .connected])
    XCTAssertEqual(reportedToListener, [.disconnected, .connected])
  }

  func test_UnsubscribeAll_AfterClientSubscribed_ReleasesSubscriptionsOfClient() {
    let pubnub = makeClientWithUnansweredRequests()
    weak var channelSubscription: Subscription?
    weak var groupSubscription: Subscription?

    autoreleasepool {
      let channel = pubnub.channel(testChannel).subscription()
      let group = pubnub.channelGroup("TestGroup").subscription()
      pubnub.subscription.subscribe(to: [channel], and: [group])
      channelSubscription = channel
      groupSubscription = group
    }
    XCTAssertNotNil(channelSubscription)
    XCTAssertNotNil(groupSubscription)

    pubnub.unsubscribeAll()

    XCTAssertNil(channelSubscription)
    XCTAssertNil(groupSubscription)
  }

  func test_UnsubscribeAll_AfterClientSubscribed_SendsOneLeaveForEverything() throws {
    let leaveExpect = expectation(description: "Leave request")
    let presenceSession = MockUnansweredURLSession(delegate: nil, delegateQueue: .main)
    let pubnub = makeClientWithUnansweredRequests(presenceSession: presenceSession)
    var leaves = [URL]()
    // A second request has to reach the assertion on the count, and not end the test here
    leaveExpect.assertForOverFulfill = false

    presenceSession.onRequest = { url in
      if url.path.hasSuffix("/leave") {
        leaves.append(url)
        leaveExpect.fulfill()
      }
    }
    pubnub.subscribe(to: [testChannel, "OtherChannel"], and: ["TestGroup"])

    pubnub.unsubscribeAll()
    wait(for: [leaveExpect], timeout: 1.0)
    // Further requests made by the same call would follow on the main queue
    waitForMainQueue()

    let leave = try XCTUnwrap(leaves.first)
    XCTAssertEqual(leaves.count, 1)
    XCTAssertTrue(leave.path.contains(testChannel))
    XCTAssertTrue(leave.path.contains("OtherChannel"))
    XCTAssertEqual(leave.query?.contains("channel-group=TestGroup"), true)
  }

  func test_UnsubscribeAll_InCallbackOfOldSubscription_DeliversOnlyToNewSubscription() {
    let pubnub = makeClientWithUnansweredRequests()
    let oldSubscription = pubnub.channel(testChannel).subscription()
    let newSubscription = pubnub.channel(testChannel).subscription()
    var receivedByOld = [String?]()
    var receivedByNew = [String?]()

    oldSubscription.onMessage = {
      receivedByOld.append($0.payload.stringOptional)
      pubnub.unsubscribeAll()
    }
    newSubscription.onMessage = { receivedByNew.append($0.payload.stringOptional) }
    oldSubscription.subscribe()
    deliver(mockMessagePayload(channel: testChannel, message: "before"), to: pubnub)

    newSubscription.subscribe()
    deliver(mockMessagePayload(channel: testChannel, message: "after"), to: pubnub)

    XCTAssertEqual(receivedByOld, ["before"])
    XCTAssertEqual(receivedByNew, ["after"])
  }

  // MARK: - Unsubscribe All on another thread

  func test_UnsubscribeAll_WhileSubscriptionSubscribes_ReceivesExactlyWhenSubscribed() {
    let pubnub = makeClientWithUnansweredRequests()

    for round in 1...2000 {
      let channel = "Channel\(round)"
      let subscription = pubnub.channel(channel).subscription()
      var received = 0
      subscription.onMessage = { _ in received += 1 }

      runAtTheSameTime({ subscription.subscribe() }, { pubnub.unsubscribeAll() })
      deliver(mockMessagePayload(channel: channel), to: pubnub)

      XCTAssertEqual(received, pubnub.subscribedChannels.contains(channel) ? 1 : 0, "Round \(round)")
    }
  }

  func test_UnsubscribeAll_WhileSubscriptionSetSubscribes_ReceivesExactlyWhenSubscribed() {
    let pubnub = makeClientWithUnansweredRequests()

    for round in 1...2000 {
      let channel = "Channel\(round)"
      let subscriptionSet = pubnub.subscription(targets: [pubnub.channel(channel)])
      var received = 0
      subscriptionSet.onMessage = { _ in received += 1 }

      runAtTheSameTime({ subscriptionSet.subscribe() }, { pubnub.unsubscribeAll() })
      deliver(mockMessagePayload(channel: channel), to: pubnub)

      XCTAssertEqual(received, pubnub.subscribedChannels.contains(channel) ? 1 : 0, "Round \(round)")
    }
  }

  func test_UnsubscribeAll_WhileClientSubscribes_DoesNotDropOnlyTheLatestChannel() {
    let pubnub = makeClientWithUnansweredRequests()

    for round in 1...2000 {
      let subscription = pubnub.channel("First\(round)").subscription()

      runAtTheSameTime({
        subscription.subscribe()
        pubnub.subscribe(to: ["Second\(round)"])
      }, { pubnub.unsubscribeAll() })

      let subscribedChannels = pubnub.subscribedChannels
      XCTAssertFalse(
        subscribedChannels.contains("First\(round)") && !subscribedChannels.contains("Second\(round)"),
        "Round \(round)"
      )
    }
  }

  func test_UnsubscribeAll_WhileOldSubscriptionIsCloned_DeliversNothingToClone() {
    let pubnub = makeClientWithUnansweredRequests()

    for round in 1...2000 {
      let oldSubscription = pubnub.channel(testChannel).subscription()
      let newSubscription = pubnub.channel(testChannel).subscription()
      var clone: Subscription?
      var received = 0
      oldSubscription.subscribe()

      runAtTheSameTime({ clone = oldSubscription.clone() }, { pubnub.unsubscribeAll() })
      clone?.onMessage = { _ in received += 1 }
      newSubscription.subscribe()
      deliver(mockMessagePayload(channel: testChannel), to: pubnub)

      XCTAssertEqual(received, 0, "Round \(round)")
    }
  }

  func test_UnsubscribeAll_WhileOldSubscriptionUnsubscribes_KeepsChannelOfNewSubscription() {
    let pubnub = makeClientWithUnansweredRequests()

    for round in 1...2000 {
      let oldSubscription = pubnub.channel(testChannel).subscription()
      let newSubscription = pubnub.channel(testChannel).subscription()
      oldSubscription.subscribe()

      runAtTheSameTime({ oldSubscription.unsubscribe() }, {
        pubnub.unsubscribeAll()
        newSubscription.subscribe()
      })

      XCTAssertEqual(pubnub.subscribedChannels, [testChannel], "Round \(round)")
    }
  }

  // MARK: - Clone

  func test_Clone_OfSubscribedSubscriptionSet_Receives() {
    let pubnub = makeClientWithUnansweredRequests()
    let subscriptionSet = pubnub.subscription(targets: [pubnub.channel(testChannel), pubnub.channel("OtherChannel")])
    var received = 0
    subscriptionSet.subscribe()

    let clone = subscriptionSet.clone()
    clone.onMessage = { _ in received += 1 }
    deliver(mockMessagePayload(channel: testChannel), to: pubnub)

    XCTAssertEqual(received, 1)
  }

  func test_Clone_WhileAnotherSubscriptionComesAndGoes_KeepsReceiving() {
    let pubnub = makeClientWithUnansweredRequests()
    let subscription = pubnub.channel(testChannel).subscription()
    let otherSubscription = pubnub.channel("OtherChannel").subscription()
    var clones = [Subscription]()
    var received = 0
    subscription.subscribe()

    runAtTheSameTime({
      for _ in 1...300 { clones.append(subscription.clone()) }
    }, {
      for _ in 1...300 {
        otherSubscription.subscribe()
        otherSubscription.unsubscribe()
      }
    })
    clones.forEach { $0.onMessage = { _ in received += 1 } }
    deliver(mockMessagePayload(channel: testChannel), to: pubnub)

    XCTAssertEqual(received, 300)
  }
}

// A session that reports requests and never answers them
private final class MockUnansweredURLSession: MockURLSession {
  var onRequest: ((URL) -> Void)?

  override func resume(task: MockURLSessionDataTask) {
    if let url = task.mockRequest.url {
      onRequest?(url)
    }
  }
}

fileprivate extension SubscriptionSessionTests {
  // Creates a client that stays in the Subscribe loop until a test changes that, because nothing answers its requests
  func makeClientWithUnansweredRequests(
    enableEventEngine: Bool = true,
    presenceSession: MockURLSession = MockUnansweredURLSession(delegate: nil, delegateQueue: .main)
  ) -> PubNub {
    let container = DependencyContainer(
      configuration: TestPubNubFactory.makeConfig(enableEventEngine: enableEventEngine)
    )
    container.register(
      value: makeSession(with: MockUnansweredURLSession(delegate: nil, delegateQueue: .main)),
      forKey: HTTPSubscribeSessionDependencyKey.self
    )
    container.register(
      value: makeSession(with: presenceSession),
      forKey: HTTPPresenceSessionDependencyKey.self
    )
    return PubNub(container: container)
  }

  func makeSession(with urlSession: MockURLSession) -> SessionReplaceable {
    HTTPSession(
      session: urlSession,
      delegate: HTTPSessionDelegate(),
      logger: PubNubLogger.defaultLogger(),
      sessionQueue: .main
    )
  }

  // Runs both closures on two threads and returns once both have ended
  func runAtTheSameTime(_ first: @escaping () -> Void, _ second: @escaping () -> Void) {
    DispatchQueue.concurrentPerform(iterations: 2) { $0 == 0 ? first() : second() }
  }

  // Hands the payload to every listener the Subscribe loop would notify, and returns once their callbacks have run
  func deliver(_ payload: SubscribeMessagePayload, to pubnub: PubNub) {
    pubnub.subscription.notify { $0.emit(batch: [payload]) }
    waitForMainQueue()
  }

  // Returns once everything that is on the main queue now has run, and what that has queued in turn,
  // because some listeners are notified in two steps
  func waitForMainQueue() {
    let mainQueueExpect = expectation(description: "Main queue has run")
    DispatchQueue.main.async {
      DispatchQueue.main.async { mainQueueExpect.fulfill() }
    }
    wait(for: [mainQueueExpect], timeout: 1.0)
  }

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

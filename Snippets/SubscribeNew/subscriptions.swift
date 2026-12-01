//
//  01-subscriptions.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

// snippet.import
import PubNubSDK

// snippet.end

// snippet.pubnub
// Initializes a PubNub object with the configuration
let pubnub = PubNub(
  configuration: PubNubConfiguration(
    publishKey: "demo",
    subscribeKey: "demo",
    userId: "myUniqueUserId"
  )
)

// snippet.end

func subscriptionBasicExample() {
  // snippet.basic-usage
  // Create a subscription for a Pub/Sub channel
  let subscription = pubnub.channel("channel").subscription(options: ReceivePresenceEvents())
  // Triggers the subscription
  subscription.subscribe()
  // snippet.end
}

func subscriptionSetAddRemoveExample() {
  // snippet.subscription-set-add-remove
  // Create a reference to a Pub/Sub channel
  let weatherChannel = pubnub.channel("weather-updates")
  // Create a reference to a Pub/Sub channel group
  let newsGroup = pubnub.channelGroup("news-feed")

  // Create a SubscriptionSet object from the values above
  let subscriptionSet = pubnub.subscription(targets: [weatherChannel, newsGroup])

  // Create a subscription for another Pub/Sub channel to demonstrate
  // adding and removing to/from a SubscriptionSet
  let sportsSubscription = pubnub.channel("sports-scores").subscription()

  // An example of how to add/remove a `sportsSubscription` to/from a SubscriptionSet
  subscriptionSet.add(subscription: sportsSubscription)
  subscriptionSet.remove(subscription: sportsSubscription)

  // Triggers `.subscribe()` on the SubscriptionSet, initiating subscriptions to everything it contains
  subscriptionSet.subscribe()
  // snippet.end
}

func cloneExample() {
  // snippet.clone
  // Create a subscription set containing a Pub/Sub channel and channel group
  let subscriptionSet = pubnub.subscription(
    targets: [pubnub.channel("channel"), pubnub.channelGroup("channelGroup")],
    options: ReceivePresenceEvents()
  )
  // Create a subscription for a Pub/Sub channel
  let subscription = pubnub
    .channel("channelName")
    .subscription()

  let clonedSubscriptionSet = subscriptionSet.clone()
  let clonedSubscription = subscription.clone()
  // snippet.end
}

func unsubscribeExample() {
  let subscriptionSet = pubnub.subscription(
    targets: [pubnub.channel("channel"), pubnub.channelGroup("channelGroup")],
    options: ReceivePresenceEvents()
  )
  let subscription = pubnub
    .channel("channelName")
    .subscription()

  // snippet.unsubscribe
  subscription.unsubscribe()
  subscriptionSet.unsubscribe()
  // snippet.end
}

// snippet.subscription
// Create a subscription for a Pub/Sub channel
let subscription = pubnub
  .channel("channelName")
  .subscription()

// snippet.end

// snippet.data-sync-subscription
// Create a subscription for a custom projection of a Data Sync entity
let dataSyncSubscription = pubnub
  .dataSyncEntity("match-1")
  .subscription(projection: "stats")

// snippet.end

// snippet.data-sync-entity-subscription
// Subscribe to the entity's own ID channel and receive its Data Sync events
let entitySubscription = pubnub
  .dataSyncEntity("product-sneaker-42")
  .subscription()

entitySubscription.onDataSync = { dataSyncEvent in
  print("Received on \(dataSyncEvent.channel): \(dataSyncEvent.change)")
}

entitySubscription.subscribe()

// snippet.end

// snippet.data-sync-projection-channels
// Subscribe to the base projection and to a named projection of the same entity
let baseProjectionSubscription = pubnub
  .dataSyncEntity("course-swift-basics")
  .subscription()

let statsProjectionSubscription = pubnub
  .dataSyncEntity("course-swift-basics")
  .subscription(projection: "stats")

baseProjectionSubscription.subscribe()
statsProjectionSubscription.subscribe()

// snippet.end

// snippet.on-message
// Defines a custom type that can be used to decode the message payload
struct Person: JSONCodable {
  var lastName: String
  var firstName: String
  var age: Int
}

// Add a listener for Message events
subscription.onMessage = { message in
  // Example showing how to decode the message payload as the custom Person type defined above
  if let person = try? message.payload.decode(Person.self) {
    print("Person object decoded successfully")
    print("Person details: \(person.lastName), \(person.firstName), \(person.age)")
  }
  // Example showing how to decode the message payload as a raw [String: Any] dictionary
  else if let dictionary = message.payload.codableValue.dictionaryOptional {
    print("Dictionary decoded successfully: \(dictionary)")
  }
  // Example showing how to decode the message payload as a raw [Any] array
  else if let array = message.payload.codableValue.arrayOptional {
    print("Array decoded successfully: \(array)")
  }
  // Example showing how to decode the message payload as a String scalar value.
  // If you need other scalar types, you can use the properties listed below:
  //
  // - .intOptional - to decode payload as an Int value
  // - .boolOptional - to decode payload as a Bool value
  // - .doubleOptional - to decode payload as a Double value
  else if let scalarValue = message.payload.codableValue.stringOptional {
    print("Scalar value: \(scalarValue)")
  }
  // Fallback when the message payload cannot be decoded
  else {
    print("Failed to decode the message payload")
  }
}
// snippet.end

// snippet.on-presence
// Add a listener to receive Presence events (requires a subscription with presence)
subscription.onPresence = { presenceChange in
  for action in presenceChange.actions {
    switch action {
    case let .join(uuids):
      print("Occupants joined at \(presenceChange.timetoken): \(uuids)")
    case let .leave(uuids):
      print("Occupants left at \(presenceChange.timetoken): \(uuids)")
    case let .timeout(uuids):
      print("Occupants timed-out at \(presenceChange.timetoken): \(uuids)")
    case let .stateChange(uuid, state):
      print("\(uuid) changed state to \(state) at \(presenceChange.timetoken)")
    }
  }
}
// snippet.end

// snippet.on-message-action
// Add a listener to receive Message Action events
subscription.onMessageAction = { messageActionEvent in
  switch messageActionEvent {
  case let .added(messageAction):
    print("Message action added in \(messageAction.channel) channel at message timetoken \(messageAction.messageTimetoken)")
  case let .removed(messageAction):
    print("A message reaction with the timetoken of \(messageAction.actionTimetoken) has been removed")
  }
}
// snippet.end

// snippet.on-app-context
// Add a listener to receive App Context user, channel, and membership metadata events
subscription.onAppContext = { appContextEvent in
  switch appContextEvent {
  case let .userMetadataSet(changeset):
    print("User metadata changes detected for \(changeset.metadataId) at \(changeset.updated).")
    print("All changes made to the object: \(changeset.changes)")
    print("To apply these changes, fetch the relevant object and call `changeset.apply(to: otherUserMetadata)`.")
  case let .userMetadataRemoved(metadataId):
    print("Metadata for User \(metadataId) removed")
  case let .channelMetadataSet(changeset):
    print("Channel metadata changes detected for \(changeset.metadataId) at \(changeset.updated).")
    print("All changes made to the object: \(changeset.changes)")
    print("To apply these changes, fetch the relevant object and call `changeset.apply(to: otherChannelMetadata)`.")
  case let .channelMetadataRemoved(metadataId: metadataId):
    print("Metadata for channel \(metadataId) removed")
  case let .membershipMetadataSet(membership):
    print("Membership set between \(membership.userMetadataId) and \(membership.channelMetadataId)")
  case let .membershipMetadataRemoved(membership):
    print("Membership removed between \(membership.userMetadataId) and \(membership.channelMetadataId)")
  }
}
// snippet.end

// snippet.on-data-sync
// Add a listener to receive Data Sync entity and relationship events
dataSyncSubscription.onDataSync = { dataSyncEvent in
  print("Received on \(dataSyncEvent.channel) at \(dataSyncEvent.timetoken)")

  // Create and update changes can be read two ways: switch on `object` to handle each type
  // separately, or read `entity` / `relationship` to handle every type the same way
  switch dataSyncEvent.change {
  case let .entityCreated(entityEvent):
    switch entityEvent.object {
    case let .user(user):
      print("User \(user.id) was created.")
    case let .channel(channel):
      print("Channel \(channel.id) was created.")
    case let .custom(entity):
      print("Entity \(entity.id) of class \(entity.className) was created.")
    }
  case let .entityUpdated(entityEvent):
    let entity = entityEvent.entity
    print("Entity \(entity.id) was updated.")
    print("Entity kind: \(entityEvent.kind)")
  case let .entityDeleted(entityEvent):
    let removedEntity = entityEvent.removed
    print("Entity \(removedEntity.id) was deleted.")
    print("Entity kind: \(entityEvent.kind)")
  case let .relationshipCreated(relationshipEvent):
    switch relationshipEvent.object {
    case let .membership(membership):
      print("User \(membership.userId) joined channel \(membership.channelId).")
    case let .custom(relationship):
      print("Relationship \(relationship.id) of class \(relationship.className) was created.")
    }
  case let .relationshipUpdated(relationshipEvent):
    let relationship = relationshipEvent.relationship
    print("Relationship \(relationship.id) was updated.")
    print("Relationship kind: \(relationshipEvent.kind)")
  case let .relationshipDeleted(relationshipEvent):
    let removedRelationship = relationshipEvent.removed
    print("Relationship \(removedRelationship.id) was deleted.")
    // Sides A and B are the two participants; for a membership, A is the channel and B the user
    print("Relationship between \(removedRelationship.entityAId) and \(removedRelationship.entityBId) was removed.")
    print("Relationship kind: \(relationshipEvent.kind)")
  case let .unknown(unknownEvent):
    // An object type or action this SDK version doesn't recognize
    print("Unrecognized \(unknownEvent.type) change: \(unknownEvent.event)")
  }
}
// snippet.end

// snippet.on-file-event
// Add a listener to receive File events
subscription.onFileEvent = { fileEvent in
  if case let .uploaded(fileInfo) = fileEvent {
    print("File uploaded: \(fileInfo)")
  }
}
// snippet.end

// snippet.on-events
// Add a batched subscription event that possibly contains multiple events
subscription.onEvents = { events in
  print("Received events: \(events)")
}
// snippet.end

// snippet.on-event
// Add a listener to capture single event
subscription.onEvent = { event in
  switch event {
  case let .messageReceived(message):
    print("Message Received: \(message) Publisher: \(message.publisher ?? "defaultUUID")")
  case let .signalReceived(signal):
    print("Signal Received: \(signal)")
  case let .presenceChanged(presence):
    print("Presence event: \(presence)")
  case let .appContextChanged(appContextEvent):
    print("App Context metadata change event: \(appContextEvent)")
  case let .messageActionChanged(messageActionEvent):
    print("Message Reaction event: \(messageActionEvent)")
  case let .fileChanged(fileEvent):
    print("File event: \(fileEvent)")
  case let .dataSyncChanged(dataSyncEvent):
    print("Data Sync event: \(dataSyncEvent)")
  @unknown default:
    break
  }
}
// snippet.end

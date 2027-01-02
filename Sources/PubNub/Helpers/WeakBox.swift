//
//  WeakBox.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

/// A container that stores a `weak` reference to its `Element`
final class WeakBox<Element>: Hashable where Element: AnyObject, Element: Hashable {
  /// The stored element
  weak var underlying: Element?
  /// The hash value of the underlying element
  private let underlyingHashValue: Int

  init(_ value: Element) {
    underlying = value
    var hasher = Hasher()
    value.hash(into: &hasher)
    underlyingHashValue = hasher.finalize()
  }

  static func == (lhs: WeakBox<Element>, rhs: WeakBox<Element>) -> Bool {
    return lhs.underlyingHashValue == rhs.underlyingHashValue
  }

  func hash(into hasher: inout Hasher) {
    hasher.combine(underlyingHashValue)
  }
}

struct WeakSet<Element> where Element: AnyObject, Element: Hashable {
  private var elements: Atomic<Set<WeakBox<Element>>> = Atomic([])

  init(_ elements: [Element]) {
    self.elements.lockedWrite { [elements] currentValue in
      elements.forEach { element in
        currentValue.update(with: WeakBox(element))
      }
    }
  }

  // NSSet Operations
  var allObjects: [Element] {
    return elements.lockedRead { $0.compactMap { $0.underlying } }
  }

  var count: Int {
    elements.lockedRead { $0.count }
  }

  mutating func update(_ element: Element) {
    elements.lockedWrite { [element] in
      $0.update(with: WeakBox(element))
    }
  }

  mutating func remove(_ element: Element) {
    elements.lockedWrite { [element] in
      $0.remove(WeakBox(element))
    }
  }

  mutating func removeAll() {
    elements.lockedWrite { $0 = Set<WeakBox<Element>>() }
  }
}

extension WeakSet: Collection {
  var startIndex: Set<WeakBox<Element>>.Index { return elements.lockedRead { $0.startIndex } }
  var endIndex: Set<WeakBox<Element>>.Index { return elements.lockedRead { $0.endIndex } }

  subscript(position: Set<WeakBox<Element>>.Index) -> Element? {
    elements.lockedRead { $0[position].underlying }
  }

  func index(after index: Set<WeakBox<Element>>.Index) -> Set<WeakBox<Element>>.Index {
    elements.lockedRead { $0.index(after: index) }
  }
}

extension WeakSet where Element == BaseSubscriptionListener {
  // Calls the closure on the given queue with each listener that is in the set now and still exists by then.
  //
  // The closure runs code of the app, and can release the last reference to a listener or to a subscription, which then
  // unsubscribes. Both can use this set and the Subscribe loop again, so no lock may be held around it.
  func forEach(on queue: DispatchQueue, _ body: @escaping (BaseSubscriptionListener) -> Void) {
    let currentElements = elements.lockedRead { $0 }

    queue.async {
      for element in currentElements {
        element.underlying.map(body)
      }
    }
  }
}

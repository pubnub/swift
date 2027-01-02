//
//  EmitStatusEffect.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//
import Foundation

struct EmitStatusEffect: EffectHandler, CustomStringConvertible {
  let statusChange: Subscribe.ConnectionStatusChange
  let subscriptions: WeakSet<BaseSubscriptionListener>
  let queue: DispatchQueue

  func performTask(completionBlock: @escaping ([Subscribe.Event]) -> Void) {
    if let error = statusChange.error {
      subscriptions.forEach(on: queue) {
        $0.emit(subscribe: .errorReceived(error))
      }
    }
    subscriptions.forEach(on: queue) {
      $0.emit(subscribe: .connectionChanged(statusChange.newStatus))
    }
    completionBlock([])
  }

  var description: String {
    String.logDescription(of: self, arguments: [("statusChange", statusChange)])
  }
}

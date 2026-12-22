//
//  AccessManagerEncoding.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

extension String {
  /// This string percent-encoded with the canonical Access Manager encoding.
  ///
  /// Every character except `A-Z a-z 0-9 - _ .` is encoded as UTF-8 with uppercase hex, so a space becomes `%20`
  /// and `! ~ * ' ( )` are encoded too. Signatures and Revoke Token paths both depend on it.
  var accessManagerEncoded: String {
    addingPercentEncoding(withAllowedCharacters: .accessManagerUnreserved) ?? self
  }
}

private extension CharacterSet {
  /// Characters the canonical Access Manager encoding leaves unencoded
  static let accessManagerUnreserved = CharacterSet(
    charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_."
  )
}

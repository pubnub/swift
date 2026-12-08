//
//  DocsEnvironment.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

/// The keysets the docs snippet tests run against. Each role is its own keyset (see AGENTS.md, Docs Snippet Tests).
enum DocsRole: String, CaseIterable {
  /// No Access Manager. Persistence, Presence, App Context, Files, Stream Controller, Mobile Push
  case open
  /// Access Manager on. The secret key is used only by the test support to mint tokens
  case pam
  /// DataSync on, Access Manager on
  case datasync
}

/// The keys of one role, read from `PubNubDocsSnippets_Info.plist`.
///
/// The fastlane lane `docs_snippets_test` writes the plist for a run and blanks it afterwards.
/// There is no fallback to demo keys.
struct DocsKeys {
  let role: DocsRole
  let publishKey: String
  let subscribeKey: String
  let secretKey: String?
  let origin: String
}

enum DocsEnvironmentError: Error, CustomStringConvertible {
  case missingPlist
  case missingKeys(role: DocsRole, names: [String])

  var description: String {
    switch self {
    case .missingPlist:
      return "missing keys: PubNubDocsSnippets_Info.plist is not in the test bundle"
    case let .missingKeys(role, names):
      return "missing keys: the \(role.rawValue) keyset is not configured, set \(names.joined(separator: ", "))"
    }
  }
}

enum DocsEnvironment {
  private final class BundleToken {}

  private struct PlistKeyNames {
    let publish: String
    let subscribe: String
    let secret: String?
  }

  private static let plistKeys: [DocsRole: PlistKeyNames] = [
    .open: PlistKeyNames(publish: "DocsOpenPublishKey", subscribe: "DocsOpenSubscribeKey", secret: nil),
    .pam: PlistKeyNames(publish: "DocsPamPublishKey", subscribe: "DocsPamSubscribeKey", secret: "DocsPamSecretKey"),
    .datasync: PlistKeyNames(
      publish: "DocsDataSyncPublishKey", subscribe: "DocsDataSyncSubscribeKey", secret: "DocsDataSyncSecretKey"
    )
  ]

  /// The env names the lane reads for each plist key, for the "missing keys" message.
  private static let envNames: [DocsRole: [String]] = [
    .open: ["PUBLISH_KEY", "SUBSCRIBE_KEY"],
    .pam: ["PAM_PUBLISH_KEY", "PAM_SUBSCRIBE_KEY", "PAM_SECRET_KEY"],
    .datasync: ["DS_PUBLISH_KEY", "DS_SUBSCRIBE_KEY", "DS_SECRET_KEY"]
  ]

  static func keys(for role: DocsRole) throws -> DocsKeys {
    let values = try plistValues()
    let names = plistKeys[role] ?? PlistKeyNames(publish: "", subscribe: "", secret: nil)

    guard
      let publishKey = nonEmpty(values[names.publish]),
      let subscribeKey = nonEmpty(values[names.subscribe])
    else {
      throw DocsEnvironmentError.missingKeys(role: role, names: envNames[role] ?? [])
    }

    let secretKey = names.secret.flatMap { nonEmpty(values[$0]) }
    if names.secret != nil, secretKey == nil {
      throw DocsEnvironmentError.missingKeys(role: role, names: envNames[role] ?? [])
    }

    return DocsKeys(
      role: role,
      publishKey: publishKey,
      subscribeKey: subscribeKey,
      secretKey: secretKey,
      origin: nonEmpty(values["DocsOrigin"]) ?? "ps.pndsn.com"
    )
  }

  /// Every key value of every configured role, for redaction.
  static func secretValues() -> [String] {
    guard let values = try? plistValues() else {
      return []
    }
    return values.filter { $0.key != "DocsOrigin" }.compactMap { nonEmpty($0.value) }
  }

  private static func plistValues() throws -> [String: String] {
    guard
      let url = Bundle(for: BundleToken.self).url(forResource: "PubNubDocsSnippets_Info", withExtension: "plist"),
      let dictionary = NSDictionary(contentsOf: url) as? [String: Any]
    else {
      throw DocsEnvironmentError.missingPlist
    }
    return dictionary.compactMapValues { $0 as? String }
  }

  private static func nonEmpty(_ value: String?) -> String? {
    guard let value, !value.isEmpty else {
      return nil
    }
    return value
  }
}

/// Masks key values and key-shaped strings in any text the suite prints or puts in a failure message.
enum DocsRedact {
  static func redact(_ text: String) -> String {
    var result = text
    for value in DocsEnvironment.secretValues() {
      result = result.replacingOccurrences(of: value, with: "<redacted>")
    }
    let shapes = "(pub-c-|sub-c-|sec-c-)[A-Za-z0-9-]+"
    result = result.replacingOccurrences(of: shapes, with: "$1<redacted>", options: .regularExpression)
    return result.replacingOccurrences(of: "qEF2[A-Za-z0-9_~.=-]{20,}", with: "<token>", options: .regularExpression)
  }
}

//
//  Manifest.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

/// The coverage manifest, `DocsSnippets/coverage.json`: one generated record per region of the DocsSnippets folder.
///
/// Keys are `<file>#<id>`, with `file` relative to the DocsSnippets folder. The docs check reads the same keys.
enum DocsManifest {
  /// One region of the DocsSnippets folder.
  struct Entry: Equatable {
    let file: String
    let id: String
    /// The test that runs the region, or the test a `used-by` marker names. `nil` for a compile-only region.
    let test: String?
    /// The keyset role the test builds its client on (`open`, `pam` or `datasync`), or `nil`.
    let role: String?
    /// `live`, `compile-only` or `exception`.
    let mode: String
    /// The reason of a `compile-only` entry, or `nil`.
    let reason: String?
  }

  /// One embed that is reviewed and not run, from `snippet-exceptions.json`.
  struct Exception: Decodable, Equatable {
    let file: String
    let id: String
    let reason: String
  }

  /// The one field of a `coverage.json` record that the docs check reads.
  struct CoverageRecord: Decodable {
    let mode: String
  }

  private struct ExceptionFile: Decodable {
    let exceptions: [Exception]
  }

  /// The DocsSnippets folder.
  static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

  static var coverageURL: URL {
    root.appendingPathComponent("coverage.json")
  }

  static var exceptionsURL: URL {
    root.appendingPathComponent("snippet-exceptions.json")
  }

  static func key(file: String, id: String) -> String {
    "\(file)#\(id)"
  }

  /// `path` relative to the DocsSnippets folder, the form the manifest, the exceptions and the docs check use.
  static func relativePath(_ path: String) -> String {
    let prefix = root.path + "/"
    return path.hasPrefix(prefix) ? String(path.dropFirst(prefix.count)) : path
  }

  static func loadExceptions() throws -> [Exception] {
    let data = try Data(contentsOf: exceptionsURL)
    return try JSONDecoder().decode(ExceptionFile.self, from: data).exceptions
  }

  /// Every `coverage.json` key with its mode.
  static func loadCoverage() throws -> [String: String] {
    let data = try Data(contentsOf: coverageURL)
    let records = try JSONDecoder().decode([String: CoverageRecord].self, from: data)
    return records.mapValues(\.mode)
  }

  /// One entry per region of `files`, keyed by ``key(file:id:)``.
  static func generate(files: [URL], exceptions: [Exception]) -> [String: Entry] {
    let sources = files.map { LintSource(url: $0) }
    let listed = Set(exceptions.map { key(file: $0.file, id: $0.id) })
    var entries: [String: Entry] = [:]
    for (url, source) in zip(files, sources) {
      let file = relativePath(url.path)
      for region in SnippetScan.scan(fileURL: url).regions {
        let marker = LintMarker(line: source.line(at: region.endLine))
        let functionReason = source.compileOnlyReason(aboveFunctionOf: region.startLine - 1)
        let entryKey = key(file: file, id: region.id)
        let compileOnly = marker.isCompileOnly || functionReason != nil
        let mode = listed.contains(entryKey) ? "exception" : (compileOnly ? "compile-only" : "live")
        // A compile-only region runs no test, so it has no test and no role.
        let test = mode == "compile-only" ? nil : (marker.usedByTest ?? region.enclosingTest)
        entries[entryKey] = Entry(
          file: file,
          id: region.id,
          test: test,
          role: testBody(named: test, in: source, peers: sources).flatMap(role(in:)),
          mode: mode,
          reason: mode == "compile-only" ? (marker.compileOnlyReason ?? functionReason) : nil
        )
      }
    }
    return entries
  }

  /// The role the first `docsClient(.<role>` or `docsLiveCopy(of:..., role: .<role>` of a test body names.
  /// `docsServer` and `docsLiveServer` count the same way.
  static func role(in body: String) -> String? {
    LintPattern.capture(roleExpression, group: 1, in: body) ?? LintPattern.capture(roleExpression, group: 2, in: body)
  }

  private static let roleExpression = LintPattern.compile(
    #"docs(?:Client|Server)\(\s*\.(open|pam|datasync)\b|docsLive(?:Copy|Server)\([\s\S]*?role:\s*\.(open|pam|datasync)\b"#
  )

  /// The body of `name`: first in the same file, then in a file of the same folder (for `used-by`).
  private static func testBody(named name: String?, in source: LintSource, peers: [LintSource]) -> String? {
    guard let name = name else {
      return nil
    }
    let candidates = [source] + peers.filter { $0.folder == source.folder }
    return candidates.lazy.compactMap { $0.methodBody(named: name) }.first
  }

  /// The manifest text: sorted keys, two-space indent, `null` for a missing role or test, a trailing newline.
  static func render(_ entries: [String: Entry]) -> String {
    guard !entries.isEmpty else {
      return "{}\n"
    }
    let sorted = entries.sorted { $0.key < $1.key }
    var lines = ["{"]
    for (position, pair) in sorted.enumerated() {
      let entry = pair.value
      var fields = [
        "\"file\": \(quoted(entry.file))",
        "\"id\": \(quoted(entry.id))",
        "\"mode\": \(quoted(entry.mode))"
      ]
      if let reason = entry.reason {
        fields.append("\"reason\": \(quoted(reason))")
      }
      fields += ["\"role\": \(optional(entry.role))", "\"test\": \(optional(entry.test))"]
      lines.append("  \(quoted(pair.key)): {")
      for (index, field) in fields.enumerated() {
        lines.append("    \(field)" + (index == fields.count - 1 ? "" : ","))
      }
      lines.append("  }" + (position == sorted.count - 1 ? "" : ","))
    }
    lines.append("}")
    return lines.joined(separator: "\n") + "\n"
  }

  private static func optional(_ value: String?) -> String {
    value.map(quoted) ?? "null"
  }

  /// A JSON string literal. Only quotes, backslashes and control characters need escapes here.
  private static func quoted(_ text: String) -> String {
    var result = "\""
    for scalar in text.unicodeScalars {
      switch scalar {
      case "\"":
        result += "\\\""
      case "\\":
        result += "\\\\"
      case "\n":
        result += "\\n"
      default:
        if scalar.value < 0x20 {
          result += String(format: "\\u%04x", Int(scalar.value))
        } else {
          result.unicodeScalars.append(scalar)
        }
      }
    }
    return result + "\""
  }
}

//
//  SnippetExtractor.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

/// A line-by-line port of the docs site extractor (`src/helper/codeSnippetFetcher.ts` in the docs repo,
/// functions `resolveSnippet`, `extractSnippets` and `unindentCode`, as of commit `94baa335a`).
///
/// It exists so every offline check sees exactly the text a reader sees.
/// `DocsSnippetToolsTests` proves it against fixtures produced by the TypeScript function itself.
/// When the docs extractor changes, port the change here and regenerate the fixtures.
enum SnippetExtractor {
  /// The docs default prefix list (`DEFAULT_SNIPPET_PREFIXES`).
  static let defaultPrefixes = ["// ", "# ", "/* ", "<!-- ", "<%-- "]

  /// JavaScript `\s` (WhiteSpace and LineTerminator), so regex and trim behave as in the browser.
  private static let whitespaceClass =
    "[\\t\\n\\u000B\\f\\r \\u00A0\\u1680\\u2000-\\u200A\\u2028\\u2029\\u202F\\u205F\\u3000\\uFEFF]"
  private static let whitespaceUnits: Set<UInt16> = {
    var units: Set<UInt16> = [0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x20, 0xA0, 0x1680, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF]
    units.formUnion(0x2000...0x200A)
    return units
  }()

  /// The snippet text the docs render for `id`, or `nil` when the docs show "Snippet not found".
  static func docsExtract(_ content: String, id: String, prefixes: [String] = defaultPrefixes) -> String? {
    let lines = extractSnippets(content, ids: [id], prefixes: prefixes)
    return lines.isEmpty ? nil : lines.joined(separator: "\n")
  }

  /// Port of `extractSnippets`. Returns the concatenated lines of every requested id that was found.
  static func extractSnippets(_ content: String, ids: [String], prefixes prefixInput: [String]) -> [String] {
    if ids.isEmpty {
      return [content]
    }

    let prefixes = prefixInput.isEmpty ? ["// "] : prefixInput
    let lines = content.components(separatedBy: "\n")
    let combined = prefixes.map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|")
    let ws = whitespaceClass
    let anySnippet = regex("^\(ws)*(\(combined))\(ws)*snippet\\.([a-zA-Z0-9_-]+)\(ws)*$")
    let hide = regex("^\(ws)*(\(combined))\(ws)*snippet\\.hide\(ws)*$")
    let show = regex("^\(ws)*(\(combined))\(ws)*snippet\\.show\(ws)*$")
    let blueprint = regex("^\(ws)*(\(combined))\(ws)*blueprint\\.[a-zA-Z0-9_-]+\(ws)*$")

    var result: [String] = []

    for snippetId in ids {
      for prefix in prefixes {
        let escapedPrefix = NSRegularExpression.escapedPattern(for: prefix)
        // The docs insert the id unescaped, so do the same.
        guard let start = try? NSRegularExpression(pattern: "^\(ws)*\(escapedPrefix)\(ws)*snippet\\.\(snippetId)\(ws)*$") else {
          continue
        }
        let end = regex("^\(ws)*\(escapedPrefix)\(ws)*snippet\\.end\(ws)*$")

        guard let markerIndex = lines.firstIndex(where: { matches(start, $0) }) else {
          continue
        }
        let startIndex = markerIndex + 1
        let endIndex = snippetEndIndex(lines, from: startIndex, snippetId: snippetId, end: end, anySnippet: anySnippet)
        let processed = visibleLines(lines[startIndex..<max(startIndex, endIndex)], hide: hide, show: show, blueprint: blueprint)

        let unindented = unindent(processed)
        if !unindented.isEmpty {
          result.append(contentsOf: unindented)
          break
        }
      }
    }

    return result
  }

  /// Index of the line that ends a snippet body: its end marker, another snippet marker, or the end of the content.
  private static func snippetEndIndex(
    _ lines: [String],
    from startIndex: Int,
    snippetId: String,
    end: NSRegularExpression,
    anySnippet: NSRegularExpression
  ) -> Int {
    for index in startIndex..<lines.count {
      let line = lines[index]
      if matches(end, line) {
        return index
      }
      if let matchedId = capture(anySnippet, group: 2, in: line),
         matchedId != "hide", matchedId != "show", matchedId != snippetId {
        return index
      }
    }
    return lines.count
  }

  /// Drops the snippet marker lines and the lines between `snippet.hide` and `snippet.show`.
  private static func visibleLines(
    _ lines: ArraySlice<String>,
    hide: NSRegularExpression,
    show: NSRegularExpression,
    blueprint: NSRegularExpression
  ) -> [String] {
    var processed: [String] = []
    var isHidden = false
    for line in lines {
      if matches(hide, line) {
        isHidden = true
        continue
      }
      if matches(show, line) {
        isHidden = false
        continue
      }
      if matches(blueprint, line) {
        continue
      }
      if !isHidden {
        processed.append(line)
      }
    }
    return processed
  }

  /// Port of `unindentCode`: removes the smallest leading whitespace count of the non-blank lines.
  /// Counts and cuts in UTF-16 units, as JavaScript `search` and `substring` do. A tab counts as one.
  static func unindent(_ lines: [String]) -> [String] {
    var minIndent = Int.max
    for line in lines where !isBlank(line) {
      if let indent = firstNonWhitespace(line), indent < minIndent {
        minIndent = indent
      }
    }
    if minIndent == Int.max || minIndent == 0 {
      return lines
    }
    return lines.map { line in
      if isBlank(line) {
        return line
      }
      let units = Array(line.utf16)
      return String(decoding: units[min(minIndent, units.count)...], as: UTF16.self)
    }
  }

  private static func isBlank(_ line: String) -> Bool {
    line.utf16.allSatisfy { whitespaceUnits.contains($0) }
  }

  private static func firstNonWhitespace(_ line: String) -> Int? {
    line.utf16.firstIndex { !whitespaceUnits.contains($0) }.map { line.utf16.distance(from: line.utf16.startIndex, to: $0) }
  }

  private static func regex(_ pattern: String) -> NSRegularExpression {
    // The patterns above are fixed. If one fails to compile, it matches nothing, and the fixture test reports it.
    (try? NSRegularExpression(pattern: pattern)) ?? neverMatching
  }

  private static let neverMatching: NSRegularExpression = {
    // `(?!)` is a valid pattern that never matches. The fallback keeps this file free of force unwraps.
    (try? NSRegularExpression(pattern: "(?!)")) ?? NSRegularExpression()
  }()

  private static func matches(_ regex: NSRegularExpression, _ line: String) -> Bool {
    regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil
  }

  private static func capture(_ regex: NSRegularExpression, group: Int, in line: String) -> String? {
    guard
      let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
      let range = Range(match.range(at: group), in: line)
    else {
      return nil
    }
    return String(line[range])
  }
}

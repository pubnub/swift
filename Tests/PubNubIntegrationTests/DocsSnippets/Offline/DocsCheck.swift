//
//  DocsCheck.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

/// The docs-side check. Every `<EmbeddedCode>` of the Swift docs that points at `pubnub/swift` must name a
/// (path, id) pair that the manifest lists for a file in the DocsSnippets folder. A pair with any other path
/// is reported as outside the docs snippet tests.
///
/// Pairs are counted once across pages, so the count is the number of distinct (path, id) embeds.
enum DocsCheck {
  /// The only ref an embed may point at.
  static let requiredRef = "refs/heads/master"

  /// The DocsSnippets folder as a repository-relative path. Embeds under it are checked against the manifest.
  static let snippetsFolderPrefix = "Tests/PubNubIntegrationTests/DocsSnippets/"

  enum Classification: String, CaseIterable {
    case live
    case compileOnly = "compile-only"
    case exception
    case outsideTests = "outside tests"
    case notCovered = "NOT COVERED"
  }

  /// One embedded region: the repository path of its file and its id.
  struct Pair: Hashable {
    let path: String
    let id: String

    /// `path#id`, the form the summary prints.
    var label: String {
      "\(path)#\(id)"
    }
  }

  /// One embed occurrence on a docs page.
  struct Embed: Equatable {
    let page: String
    let url: String
    let pair: Pair
    let ref: String
  }

  /// One pair on one page, used to count each pair once per page.
  struct PagePair: Hashable {
    let page: String
    let pair: Pair
  }

  struct Report {
    let pages: Int
    /// Distinct (page, path, id) embeds.
    let embeds: Int
    /// Each distinct (path, id) pair with its class.
    let classes: [Pair: Classification]
    /// Distinct embeds per page and class.
    let pageCounts: [String: [Classification: Int]]
    /// Each NOT COVERED pair with the pages that embed it.
    let notCovered: [Pair: [String]]
    /// Each pair whose path is outside the DocsSnippets folder, with the pages that embed it.
    let outside: [Pair: [String]]
    /// Every embed whose ref is not ``DocsCheck/requiredRef``.
    let wrongRefs: [Embed]

    /// A plain-text table: counts per class, counts per page, then the outside-tests, NOT COVERED and wrong-ref lists.
    var summary: String {
      var lines = [
        "docs check: \(pages) pages, \(embeds) distinct embeds on pages, \(classes.count) distinct (path, id) pairs",
        "",
        "class           pairs"
      ]
      for classification in Classification.allCases {
        let count = classes.values.filter { $0 == classification }.count
        lines.append(classification.rawValue.padding(toLength: 16, withPad: " ", startingAt: 0) + "\(count)")
      }
      lines.append("wrong ref     \(wrongRefs.count)")
      lines.append("")
      lines.append("per page (distinct embeds):")
      for page in pageCounts.keys.sorted() {
        let counts = pageCounts[page] ?? [:]
        let cells = Classification.allCases.map { "\($0.rawValue)=\(counts[$0, default: 0])" }
        lines.append("  \(page)  " + cells.joined(separator: "  "))
      }
      lines.append("")
      lines.append("outside the docs snippet tests (\(outside.count)):")
      for pair in outside.keys.sorted(by: { $0.label < $1.label }) {
        let pages = (outside[pair] ?? []).sorted().joined(separator: ", ")
        lines.append("  \(pair.label)  <- \(pages)")
      }
      lines.append("")
      lines.append("NOT COVERED (\(notCovered.count)):")
      for pair in notCovered.keys.sorted(by: { $0.label < $1.label }) {
        let pages = (notCovered[pair] ?? []).sorted().joined(separator: ", ")
        lines.append("  \(pair.label)  <- \(pages)")
      }
      lines.append("")
      lines.append("wrong ref (\(wrongRefs.count)):")
      for embed in wrongRefs {
        lines.append("  \(embed.page): ref \"\(embed.ref)\" in \(embed.url)")
      }
      return lines.joined(separator: "\n")
    }
  }

  /// Reads every non-draft Swift docs page under `docsRoot` and classifies each distinct embedded pair.
  static func run(docsRoot: URL, coverage: [String: String]) throws -> Report {
    var pagesRead = 0
    var occurrences: [Embed] = []
    for url in pageFiles(docsRoot: docsRoot) {
      let text = try String(contentsOf: url, encoding: .utf8)
      guard !isDraft(text) else {
        continue
      }
      pagesRead += 1
      occurrences += embeds(inPage: text, page: relativePath(url, docsRoot: docsRoot))
    }

    var classes: [Pair: Classification] = [:]
    var pageCounts: [String: [Classification: Int]] = [:]
    var notCovered: [Pair: [String]] = [:]
    var outside: [Pair: [String]] = [:]
    var seen: Set<PagePair> = []
    var wrongRefs: [Embed] = []
    for embed in occurrences {
      let classification = resolve(path: embed.pair.path, id: embed.pair.id, coverage: coverage)
      classes[embed.pair] = classification
      if embed.ref != requiredRef {
        wrongRefs.append(embed)
      }
      guard seen.insert(PagePair(page: embed.page, pair: embed.pair)).inserted else {
        continue
      }
      pageCounts[embed.page, default: [:]][classification, default: 0] += 1
      if classification == .notCovered {
        notCovered[embed.pair, default: []].append(embed.page)
      }
      if classification == .outsideTests {
        outside[embed.pair, default: []].append(embed.page)
      }
    }
    return Report(
      pages: pagesRead,
      embeds: seen.count,
      classes: classes,
      pageCounts: pageCounts,
      notCovered: notCovered,
      outside: outside,
      wrongRefs: wrongRefs
    )
  }

  /// How a (path, id) pair resolves. A path in the DocsSnippets folder is looked up directly in the manifest.
  /// Any other path is outside the docs snippet tests.
  static func resolve(path: String, id: String, coverage: [String: String]) -> Classification {
    guard path.hasPrefix(snippetsFolderPrefix) else {
      return .outsideTests
    }
    let file = String(path.dropFirst(snippetsFolderPrefix.count))
    return modeClass(coverage[DocsManifest.key(file: file, id: id)])
  }

  /// The class of a `coverage.json` mode. A missing or unknown mode is NOT COVERED.
  static func modeClass(_ mode: String?) -> Classification {
    switch mode {
    case "live":
      return .live
    case "compile-only":
      return .compileOnly
    case "exception":
      return .exception
    default:
      return .notCovered
    }
  }

  /// The Swift docs pages: `docs/sdks/swift.md` and every `.md` or `.mdx` under `docs/sdks/swift/`.
  static func pageFiles(docsRoot: URL) -> [URL] {
    var pages: [URL] = []
    let overview = docsRoot.appendingPathComponent("docs/sdks/swift.md")
    if FileManager.default.fileExists(atPath: overview.path) {
      pages.append(overview)
    }
    let folder = docsRoot.appendingPathComponent("docs/sdks/swift", isDirectory: true)
    guard let enumerator = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil) else {
      return pages.sorted { $0.path < $1.path }
    }
    for case let url as URL in enumerator where ["md", "mdx"].contains(url.pathExtension) {
      pages.append(url)
    }
    return pages.sorted { $0.path < $1.path }
  }

  /// Whether the front matter of a page sets `draft: true`.
  static func isDraft(_ text: String) -> Bool {
    let lines = text.components(separatedBy: "\n")
    guard lines.first?.trimmingCharacters(in: .whitespaces) == "---" else {
      return false
    }
    for line in lines.dropFirst() {
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      if trimmed == "---" {
        return false
      }
      if LintPattern.matches(draftExpression, trimmed) {
        return true
      }
    }
    return false
  }

  private static let draftExpression = LintPattern.compile(#"^draft:\s*true\s*$"#)
  private static let tagExpression = LintPattern.compile(#"<EmbeddedCode\b[\s\S]*?/>"#)
  private static let urlExpression = LintPattern.compile(#"\burl=\{?\s*(?:'([^']*)'|"([^"]*)")"#)
  private static let snippetsExpression = LintPattern.compile(#"\bsnippets=\{\[([^\]]*)\]\}"#)
  private static let itemExpression = LintPattern.compile(#"'([^']*)'|"([^"]*)""#)

  /// The embeds of one page that point at `pubnub/swift`, one per listed id. A tag without `snippets` gives id "".
  static func embeds(inPage text: String, page: String) -> [Embed] {
    var embeds: [Embed] = []
    for tag in tags(in: text) {
      guard let url = LintPattern.allCaptures(urlExpression, in: tag).first, url.contains("pubnub/swift") else {
        continue
      }
      let (ref, path) = splitRef(url)
      let ids = snippetIds(in: tag)
      for id in ids.isEmpty ? [""] : ids {
        embeds.append(Embed(page: page, url: url, pair: Pair(path: path, id: id), ref: ref))
      }
    }
    return embeds
  }

  private static func tags(in text: String) -> [String] {
    let whole = text as NSString
    return tagExpression.matches(in: text, range: NSRange(location: 0, length: whole.length)).map {
      whole.substring(with: $0.range)
    }
  }

  private static func snippetIds(in tag: String) -> [String] {
    guard let list = LintPattern.allCaptures(snippetsExpression, in: tag).first else {
      return []
    }
    return LintPattern.allCaptures(itemExpression, in: list)
  }

  /// Splits `https://…/pubnub/swift/refs/heads/<branch>/<path>` into `refs/heads/<branch>` and `<path>`.
  /// A URL without that shape gives an empty ref, which the check reports as wrong.
  static func splitRef(_ url: String) -> (ref: String, path: String) {
    guard let marker = url.range(of: "pubnub/swift/") else {
      return ("", "")
    }
    let rest = String(url[marker.upperBound...])
    let refPrefix = "refs/heads/"
    guard rest.hasPrefix(refPrefix) else {
      return ("", rest)
    }
    let afterRefs = rest.dropFirst(refPrefix.count)
    guard let slash = afterRefs.firstIndex(of: "/") else {
      return ("", rest)
    }
    let branch = afterRefs[..<slash]
    return (refPrefix + branch, String(afterRefs[afterRefs.index(after: slash)...]))
  }

  private static func relativePath(_ url: URL, docsRoot: URL) -> String {
    let prefix = docsRoot.path + "/"
    return url.path.hasPrefix(prefix) ? String(url.path.dropFirst(prefix.count)) : url.path
  }
}

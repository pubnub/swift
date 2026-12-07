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
/// (path, id) pair that the manifest lists for a tier file. A pair whose path is an old `Snippets/` path is
/// resolved through `repoint.json` to the tier files that replaced it.
///
/// Pairs are counted once across pages, so the count is the number of distinct (path, id) embeds.
enum DocsCheck {
  /// The only ref an embed may point at.
  static let requiredRef = "refs/heads/master"

  /// The tier folder as a repository-relative path. Embeds under it are checked against the manifest.
  static let tierPrefix = "Tests/PubNubIntegrationTests/DocsSnippets/"

  /// Ids that may appear in several mapped tier files of one old path without making the pair ambiguous.
  static let sharedIds: Set<String> = ["import", "pubnub"]

  enum Classification: String, CaseIterable {
    case live
    case compileOnly = "compile-only"
    case exception
    case ambiguous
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

  /// How one (path, id) pair resolves.
  struct Resolution: Equatable {
    let classification: Classification
    /// The tier files, relative to the DocsSnippets folder, that contain the id. Empty when none does.
    let files: [String]
    /// `true` when the pair's path is an old `Snippets/` path that `repoint.json` maps.
    let viaRepoint: Bool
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
    /// Each ambiguous pair with the pages that embed it.
    let ambiguous: [Pair: [String]]
    /// Each pair that resolved through `repoint.json` to at least one tier file.
    let repointed: [Pair: Resolution]
    /// Every embed whose ref is not ``DocsCheck/requiredRef``.
    let wrongRefs: [Embed]

    /// A plain-text table: counts per class, counts per page, the old-to-new resolutions, then the ambiguous,
    /// NOT COVERED and wrong-ref lists.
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
      lines.append("resolved through repoint.json (\(repointed.count)):")
      for pair in repointed.keys.sorted(by: { $0.label < $1.label }) {
        guard let resolution = repointed[pair] else {
          continue
        }
        let targets = resolution.files.map { "\($0)#\(pair.id)" }.joined(separator: ", ")
        lines.append("  \(pair.label)  ->  \(targets)  [\(resolution.classification.rawValue)]")
      }
      lines.append("")
      lines.append("ambiguous (\(ambiguous.count)):")
      for pair in ambiguous.keys.sorted(by: { $0.label < $1.label }) {
        let pages = (ambiguous[pair] ?? []).sorted().joined(separator: ", ")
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
  static func run(docsRoot: URL, coverage: [String: String], repoint: [String: [String]]) throws -> Report {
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
    var ambiguous: [Pair: [String]] = [:]
    var repointed: [Pair: Resolution] = [:]
    var seen: Set<PagePair> = []
    var wrongRefs: [Embed] = []
    for embed in occurrences {
      let resolution = resolve(path: embed.pair.path, id: embed.pair.id, coverage: coverage, repoint: repoint)
      let classification = resolution.classification
      classes[embed.pair] = classification
      if resolution.viaRepoint && !resolution.files.isEmpty {
        repointed[embed.pair] = resolution
      }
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
      if classification == .ambiguous {
        ambiguous[embed.pair, default: []].append(embed.page)
      }
    }
    return Report(
      pages: pagesRead,
      embeds: seen.count,
      classes: classes,
      pageCounts: pageCounts,
      notCovered: notCovered,
      ambiguous: ambiguous,
      repointed: repointed,
      wrongRefs: wrongRefs
    )
  }

  /// `repoint.json`: each old `Snippets/` path with the repository paths of the tier files that replaced it.
  static func loadRepoint() throws -> [String: [String]] {
    let url = DocsManifest.root.appendingPathComponent("repoint.json")
    return try JSONDecoder().decode([String: [String]].self, from: Data(contentsOf: url))
  }

  /// How a (path, id) pair resolves. A tier path is looked up directly in the manifest. An old `Snippets/` path
  /// goes through `repoint.json`: covered when exactly one mapped file contains the id, or when several do for an id
  /// in ``sharedIds`` that they all share one mode for; ambiguous when several do otherwise. Anything else is NOT COVERED.
  static func resolve(
    path: String,
    id: String,
    coverage: [String: String],
    repoint: [String: [String]]
  ) -> Resolution {
    if path.hasPrefix(tierPrefix) {
      let file = tierRelative(path)
      let mode = coverage[DocsManifest.key(file: file, id: id)]
      return Resolution(classification: modeClass(mode), files: mode == nil ? [] : [file], viaRepoint: false)
    }
    guard let targets = repoint[path] else {
      return Resolution(classification: .notCovered, files: [], viaRepoint: false)
    }

    var matches: [(file: String, mode: String)] = []
    for target in targets {
      let file = tierRelative(target)
      guard !matches.contains(where: { $0.file == file }),
            let mode = coverage[DocsManifest.key(file: file, id: id)] else {
        continue
      }
      matches.append((file: file, mode: mode))
    }
    let files = matches.map(\.file)
    guard let first = matches.first else {
      return Resolution(classification: .notCovered, files: [], viaRepoint: true)
    }
    let sharedMode = Set(matches.map(\.mode)).count == 1
    if matches.count == 1 || (sharedIds.contains(id) && sharedMode) {
      return Resolution(classification: modeClass(first.mode), files: files, viaRepoint: true)
    }
    return Resolution(classification: .ambiguous, files: files, viaRepoint: true)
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

  /// `path` relative to the DocsSnippets folder, the form the manifest uses. A path outside the tier is returned as is.
  private static func tierRelative(_ path: String) -> String {
    path.hasPrefix(tierPrefix) ? String(path.dropFirst(tierPrefix.count)) : path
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

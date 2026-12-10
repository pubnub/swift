//
//  SnippetScan.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

/// A `// snippet.<id>` ... `// snippet.end` region found by ``SnippetScan``.
struct SnippetRegion: Equatable {
  /// Absolute path of the file that holds the region.
  let file: String
  /// The id named by the start marker.
  let id: String
  /// 1-based line of the start marker.
  let startLine: Int
  /// 1-based line of the end marker.
  let endLine: Int
  /// Name of the `func test_...` whose body contains the region, or `nil` for file-scope regions.
  let enclosingTest: String?
}

/// A defect in snippet markers, with the 1-based line where it was found.
struct SnippetProblem: Equatable {
  /// Absolute path of the file that holds the defect.
  let file: String
  /// 1-based line of the defect. `0` means the file could not be read.
  let line: Int
  /// What is wrong and how the marker should look.
  let message: String
}

/// Strict scanner for snippet markers. It works on the text of each file, line by line, so it sees the same
/// marker lines as ``SnippetExtractor``, and it reports each defect that would make a docs region wrong or ambiguous.
enum SnippetScan {
  /// Scans one file and returns its regions and every marker problem. Never throws.
  static func scan(fileURL: URL) -> (regions: [SnippetRegion], problems: [SnippetProblem]) {
    let path = fileURL.path
    let content: String
    do {
      content = try String(contentsOf: fileURL, encoding: .utf8)
    } catch {
      let problem = SnippetProblem(file: path, line: 0, message: "file cannot be read as UTF-8: \(error.localizedDescription)")
      return ([], [problem])
    }

    let lines = content.components(separatedBy: "\n")
    var walker = MarkerWalker(file: path)
    for (index, text) in lines.enumerated() {
      walker.process(text, line: index + 1)
    }
    walker.finish()

    let spans = BraceLexer.braceSpans(in: lines)
    let regions = walker.regions.map { region in
      SnippetRegion(
        file: region.file,
        id: region.id,
        startLine: region.startLine,
        endLine: region.endLine,
        enclosingTest: enclosingTest(forMarkerLine: region.startLine, lines: lines, spans: spans)
      )
    }
    return (regions, walker.problems)
  }

  /// The Swift files of the DocsSnippets folder: every `.swift` file under `DocsSnippets/` except `Support/` and `Offline/`.
  static func snippetFiles() -> [URL] {
    let docsSnippetsRoot = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()
      .deletingLastPathComponent()
    let excludedFolders: Set<String> = ["Support", "Offline"]
    guard let enumerator = FileManager.default.enumerator(
      at: docsSnippetsRoot,
      includingPropertiesForKeys: nil,
      options: [.skipsHiddenFiles]
    ) else {
      return []
    }

    let rootDepth = docsSnippetsRoot.pathComponents.count
    var files: [URL] = []
    for case let url as URL in enumerator {
      let relative = url.pathComponents.dropFirst(rootDepth)
      guard let first = relative.first else {
        continue
      }
      if excludedFolders.contains(first) {
        if relative.count == 1 {
          enumerator.skipDescendants()
        }
        continue
      }
      if url.pathExtension == "swift" || url.lastPathComponent.hasSuffix(".swift.txt") {
        files.append(url)
      }
    }
    return files.sorted { $0.path < $1.path }
  }

  /// The nearest `func test_...` above the marker line whose body still contains that line, or `nil`.
  private static func enclosingTest(forMarkerLine startLine: Int, lines: [String], spans: [BraceSpan]) -> String? {
    let markerIndex = startLine - 1
    for index in stride(from: markerIndex - 1, through: 0, by: -1) {
      guard let name = testFunctionName(in: lines[index]) else {
        continue
      }
      // The body opens at the first `{` on or after the signature line.
      guard let body = spans.first(where: { $0.open >= index }) else {
        continue
      }
      if body.open < markerIndex, body.close > markerIndex {
        return name
      }
    }
    return nil
  }

  /// Matches `^\s*func (test_[A-Za-z0-9_]+)\(` and returns the name.
  private static func testFunctionName(in text: String) -> String? {
    let body = text.drop(while: \.isWhitespace)
    guard body.hasPrefix("func ") else {
      return nil
    }
    let name = body.dropFirst(5).prefix(while: { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") })
    guard name.hasPrefix("test_"), name.count > 5, body.dropFirst(5 + name.count).first == "(" else {
      return nil
    }
    return String(name)
  }
}

/// Classifies one source line. A line is a marker only when it is `// snippet.<id>` with one space
/// and nothing but whitespace after the id. Anything that starts like a marker but is not one is malformed.
private enum MarkerLine: Equatable {
  case start(String)
  case end
  case hide
  case show
  case malformed
  case other

  init(_ text: String) {
    let body = text.drop(while: \.isWhitespace)
    guard body.hasPrefix("//") else {
      self = .other
      return
    }
    let afterSlashes = body.dropFirst(2)
    guard afterSlashes.drop(while: \.isWhitespace).hasPrefix("snippet.") else {
      self = .other
      return
    }
    guard afterSlashes.hasPrefix(" snippet.") else {
      self = .malformed
      return
    }
    let idPart = afterSlashes.dropFirst(" snippet.".count)
    let id = String(idPart.prefix(while: { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }))
    let remainder = idPart.dropFirst(id.count)
    guard !id.isEmpty, remainder.allSatisfy(\.isWhitespace) else {
      self = .malformed
      return
    }
    switch id {
    case "end":
      self = .end
    case "hide":
      self = .hide
    case "show":
      self = .show
    default:
      self = .start(id)
    }
  }
}

/// A `{` and the line of its matching `}`, as 0-based line indices. `close` is `Int.max` while unclosed.
private struct BraceSpan {
  let open: Int
  var close: Int
}

/// Walks the marker lines of one file and keeps the region state.
private struct MarkerWalker {
  /// Hidden blocks longer than this many lines are reported, because the reader would see a large gap.
  private static let hiddenLineLimit = 3

  private struct OpenRegion {
    let id: String
    let line: Int
    var hideLine: Int?
    var visibleLines: Int
  }

  let file: String
  private(set) var regions: [SnippetRegion] = []
  private(set) var problems: [SnippetProblem] = []
  private var open: OpenRegion?
  private var firstLineOfId: [String: Int] = [:]

  init(file: String) {
    self.file = file
  }

  mutating func process(_ text: String, line: Int) {
    switch MarkerLine(text) {
    case .malformed:
      let trimmed = text.trimmingCharacters(in: .whitespaces)
      report(line, "malformed snippet marker \(trimmed); expected `// snippet.<id>` with one space and a plain id")
    case .start(let id):
      start(id, line: line)
    case .end:
      end(line: line)
    case .hide:
      hide(line: line)
    case .show:
      show(line: line)
    case .other:
      countVisibleLine(text)
    }
  }

  /// Reports a region that was never closed.
  mutating func finish() {
    guard let region = open else {
      return
    }
    report(region.line, "snippet.\(region.id) has no snippet.end")
    open = nil
  }

  private mutating func start(_ id: String, line: Int) {
    if let outer = open {
      report(line, "snippet.\(id) cannot nest inside snippet.\(outer.id) opened on line \(outer.line)")
      return
    }
    if let first = firstLineOfId[id] {
      report(line, "duplicate snippet id \(id), first used on line \(first)")
    } else {
      firstLineOfId[id] = line
    }
    open = OpenRegion(id: id, line: line, hideLine: nil, visibleLines: 0)
  }

  private mutating func end(line: Int) {
    guard let region = open else {
      report(line, "snippet.end has no open region")
      return
    }
    if let hideLine = region.hideLine {
      report(hideLine, "snippet.hide has no later snippet.show in the same region")
    }
    if region.visibleLines == 0 {
      report(region.line, "region snippet.\(region.id) is empty")
    }
    regions.append(SnippetRegion(
      file: file,
      id: region.id,
      startLine: region.line,
      endLine: line,
      enclosingTest: nil
    ))
    open = nil
  }

  private mutating func hide(line: Int) {
    guard var region = open else {
      report(line, "snippet.hide is outside a region")
      return
    }
    if let hideLine = region.hideLine {
      report(line, "snippet.hide inside a block that is already hidden from line \(hideLine)")
      return
    }
    region.hideLine = line
    open = region
  }

  private mutating func show(line: Int) {
    guard var region = open else {
      report(line, "snippet.show is outside a region")
      return
    }
    guard let hideLine = region.hideLine else {
      report(line, "snippet.show has no open snippet.hide")
      return
    }
    let hiddenCount = line - hideLine - 1
    if hiddenCount > Self.hiddenLineLimit {
      report(hideLine, "hidden block is \(hiddenCount) lines; the limit is \(Self.hiddenLineLimit)")
    }
    region.hideLine = nil
    open = region
  }

  private mutating func countVisibleLine(_ text: String) {
    guard var region = open, region.hideLine == nil else {
      return
    }
    if !text.allSatisfy(\.isWhitespace) {
      region.visibleLines += 1
      open = region
    }
  }

  private mutating func report(_ line: Int, _ message: String) {
    problems.append(SnippetProblem(file: file, line: line, message: message))
  }
}

/// Finds the `{` and `}` pairs of a file outside string literals and comments. Only the enclosing-test check uses it.
private struct BraceLexer {
  private enum Mode: Equatable {
    case code
    case interpolation(parens: Int)
    case string(multiline: Bool)
    case comment
  }

  private var modes: [Mode] = [.code]
  private var spans: [BraceSpan] = []
  private var openSpans: [Int] = []

  static func braceSpans(in lines: [String]) -> [BraceSpan] {
    var lexer = BraceLexer()
    for (lineIndex, text) in lines.enumerated() {
      lexer.lex(Array(text), lineIndex: lineIndex)
    }
    return lexer.spans
  }

  private mutating func lex(_ chars: [Character], lineIndex: Int) {
    var index = 0
    while index < chars.count {
      switch modes.last ?? .code {
      case .string(let multiline):
        index += stepInString(chars, at: index, multiline: multiline)
      case .comment:
        index += stepInComment(chars, at: index)
      case .code, .interpolation:
        index += stepInCode(chars, at: index, lineIndex: lineIndex)
      }
    }
    // A single-line string cannot continue onto the next line, so drop it and anything opened inside it.
    if let stringIndex = modes.lastIndex(of: .string(multiline: false)) {
      modes.removeSubrange(stringIndex...)
    }
  }

  /// Returns how many characters were consumed.
  private mutating func stepInString(_ chars: [Character], at index: Int, multiline: Bool) -> Int {
    let char = chars[index]
    if char == "\\" {
      if Self.next(chars, index) == "(" {
        modes.append(.interpolation(parens: 0))
      }
      return 2
    }
    guard char == "\"" else {
      return 1
    }
    guard multiline else {
      modes.removeLast()
      return 1
    }
    guard Self.isTripleQuote(chars, at: index) else {
      return 1
    }
    modes.removeLast()
    return 3
  }

  private mutating func stepInComment(_ chars: [Character], at index: Int) -> Int {
    if chars[index] == "*", Self.next(chars, index) == "/" {
      modes.removeLast()
      return 2
    }
    if chars[index] == "/", Self.next(chars, index) == "*" {
      modes.append(.comment)
      return 2
    }
    return 1
  }

  private mutating func stepInCode(_ chars: [Character], at index: Int, lineIndex: Int) -> Int {
    switch chars[index] {
    case "/":
      return stepSlash(chars, at: index)
    case "\"":
      let multiline = Self.isTripleQuote(chars, at: index)
      modes.append(.string(multiline: multiline))
      return multiline ? 3 : 1
    case "{":
      spans.append(BraceSpan(open: lineIndex, close: .max))
      openSpans.append(spans.count - 1)
      return 1
    case "}":
      if let spanIndex = openSpans.popLast() {
        spans[spanIndex].close = lineIndex
      }
      return 1
    case "(":
      if case .interpolation(let parens) = modes.last ?? .code {
        modes[modes.count - 1] = .interpolation(parens: parens + 1)
      }
      return 1
    case ")":
      closeParenthesis()
      return 1
    default:
      return 1
    }
  }

  /// A `//` comment runs to the end of the line. A `/*` opens a block comment.
  private mutating func stepSlash(_ chars: [Character], at index: Int) -> Int {
    switch Self.next(chars, index) {
    case "/":
      return chars.count - index
    case "*":
      modes.append(.comment)
      return 2
    default:
      return 1
    }
  }

  private mutating func closeParenthesis() {
    guard case .interpolation(let parens) = modes.last ?? .code else {
      return
    }
    if parens == 0 {
      modes.removeLast()
    } else {
      modes[modes.count - 1] = .interpolation(parens: parens - 1)
    }
  }

  private static func next(_ chars: [Character], _ index: Int) -> Character? {
    index + 1 < chars.count ? chars[index + 1] : nil
  }

  private static func isTripleQuote(_ chars: [Character], at index: Int) -> Bool {
    index + 2 < chars.count && chars[index + 1] == "\"" && chars[index + 2] == "\""
  }
}

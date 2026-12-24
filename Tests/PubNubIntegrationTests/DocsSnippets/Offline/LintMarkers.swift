//
//  LintMarkers.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation

/// How serious a ``LintFinding`` is. Only `error` fails the lint test.
enum LintSeverity: String {
  case error
  case warning
  case note
}

/// One result of the marker lint. `line` is 1-based.
struct LintFinding: Equatable, CustomStringConvertible {
  let severity: LintSeverity
  let rule: String
  let file: String
  let line: Int
  let message: String

  var description: String {
    "\(file):\(line): \(severity.rawValue) \(rule) \(message)"
  }
}

/// The `// lint:` line that may follow a region's `snippet.end`.
enum LintMarker: Equatable {
  case none
  /// `// lint: used-by <test method>`: a file-scope region that a test in the same folder runs.
  case usedBy(String)
  /// `// lint: compile-only <reason>`: a file-scope region that only has to compile.
  case compileOnly(String)
  /// `// lint: asserted-via <helper>`: the assertion lives in a helper that the test calls.
  case assertedVia(String)

  init(line: String) {
    let prefix = "// lint:"
    let trimmed = line.trimmingCharacters(in: .whitespaces)
    guard trimmed.hasPrefix(prefix) else {
      self = .none
      return
    }
    let body = trimmed.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
    let parts = body.split(separator: " ", maxSplits: 1).map { String($0) }
    let argument = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespaces) : ""
    switch parts.first ?? "" {
    case "used-by":
      self = .usedBy(argument)
    case "compile-only":
      self = .compileOnly(argument)
    case "asserted-via":
      self = .assertedVia(argument)
    default:
      self = .none
    }
  }

  /// The test a `used-by` marker names, if any.
  var usedByTest: String? {
    if case .usedBy(let name) = self {
      return name
    }
    return nil
  }

  var isCompileOnly: Bool {
    if case .compileOnly = self {
      return true
    }
    return false
  }

  /// The reason of a `compile-only` marker, if this is one.
  var compileOnlyReason: String? {
    if case .compileOnly(let reason) = self {
      return reason
    }
    return nil
  }
}

/// A `class`, `struct`, `enum`, `extension`, `protocol` or `actor` line, as the lint sees it.
struct LintTypeDeclaration: Equatable {
  let kind: String
  let name: String
  let inheritance: String

  /// A class whose inheritance clause names `XCTestCase` directly.
  var isXCTestCaseClass: Bool {
    let parents = inheritance.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
    return kind == "class" && parents.contains("XCTestCase")
  }
}

/// Regular expressions for the lint and the docs check, compiled once.
///
/// A pattern that does not compile matches nothing. The patterns here are fixed, and the self-test
/// `test_LintMarkers_BrokenFixtures_ReportEveryRule` fails when a rule stops firing.
enum LintPattern {
  static func compile(_ pattern: String) -> NSRegularExpression {
    if let expression = try? NSRegularExpression(pattern: pattern) {
      return expression
    }
    return (try? NSRegularExpression(pattern: "(?!)")) ?? NSRegularExpression()
  }

  static let functionDeclaration = compile(#"\bfunc\s+([A-Za-z_][A-Za-z0-9_]*)\s*[(<]"#)
  static let typeDeclaration = compile(
    #"\b(class|struct|enum|extension|protocol|actor)\s+([A-Za-z_][A-Za-z0-9_]*)\b\s*(?::\s*([^{]*))?"#
  )
  static let declaredType = compile(
    #"\b(?:class|struct|enum|protocol|typealias|actor|func|extension)\s+([A-Za-z_][A-Za-z0-9_]*)"#
  )
  static let returnKeyword = compile(#"\breturn\b"#)
  static let catchKeyword = compile(#"\bcatch\b"#)

  /// The first capture `group` of the first match in `text`, or `nil`.
  static func capture(_ expression: NSRegularExpression, group: Int = 1, in text: String) -> String? {
    let whole = text as NSString
    guard let match = expression.firstMatch(in: text, range: NSRange(location: 0, length: whole.length)) else {
      return nil
    }
    let range = match.range(at: group)
    return range.location == NSNotFound ? nil : whole.substring(with: range)
  }

  /// For every match, the first of capture groups 1 and 2 that matched.
  static func allCaptures(_ expression: NSRegularExpression, in text: String) -> [String] {
    let whole = text as NSString
    var captures: [String] = []
    for match in expression.matches(in: text, range: NSRange(location: 0, length: whole.length)) {
      for group in 1..<match.numberOfRanges where match.range(at: group).location != NSNotFound {
        captures.append(whole.substring(with: match.range(at: group)))
        break
      }
    }
    return captures
  }

  static func matches(_ expression: NSRegularExpression, _ text: String) -> Bool {
    expression.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length)) != nil
  }

  /// A whole-word match of `name`.
  static func word(_ name: String) -> NSRegularExpression {
    compile("\\b" + NSRegularExpression.escapedPattern(for: name) + "\\b")
  }

  /// Lowercased letters and digits only, so `publish-dictionary` and `publishDictionary` compare equal.
  static func normalized(_ text: String) -> String {
    text.lowercased().filter { $0.isLetter || $0.isNumber }
  }
}

/// String literals in Swift source, and the literals a label or call names.
enum LiteralSearch {
  private static let quoted = LintPattern.compile(#""([^"\\\n]*)""#)
  private static let labelled = LintPattern.compile(
    #"(?<![A-Za-z0-9_])(?:channel|channels|group|channelGroup|channelGroups|and|userId|uuid|id|entityAId|entityBId"#
      + #"|userMetadataId|channelMetadataId)\s*:\s*(\[[^\]]*\]|"[^"\\\n]*")"#
  )
  private static let subscribeTo = LintPattern.compile(#"(?<![A-Za-z0-9_])to\s*:\s*(\[[^\]]*\]|"[^"\\\n]*")"#)
  private static let unsubscribeFrom = LintPattern.compile(#"(?<![A-Za-z0-9_])from\s*:\s*(\[[^\]]*\]|"[^"\\\n]*")"#)
  private static let subscribeCall = LintPattern.compile(#"(?<![A-Za-z0-9_])subscribe\("#)
  private static let unsubscribeCall = LintPattern.compile(#"(?<![A-Za-z0-9_])unsubscribe\("#)
  private static let entityCall = LintPattern.compile(
    #"\.(?:channel|channelGroup|user|uuid|entity|membership|relationship|channelMetadata|userMetadata)\(\s*("[^"\\\n]*")"#
  )

  /// Every quoted literal in `text`, without the quotes. Interpolated literals are not matched.
  static func quotedLiterals(in text: String) -> [String] {
    let whole = text as NSString
    return quoted.matches(in: text, range: NSRange(location: 0, length: whole.length)).map {
      whole.substring(with: $0.range(at: 1))
    }
  }

  /// The literals that name a resource: label values (`channel:`, `channels:`, `to:` inside `subscribe(`,
  /// `from:` inside `unsubscribe(`, ...) and entity calls (`.channel("...")`). Each with its UTF-16 offset in `text`.
  static func labelledLiterals(in text: String) -> [(literal: String, offset: Int)] {
    let whole = text as NSString
    let all = NSRange(location: 0, length: whole.length)
    let subscribeSpans = callSpans(subscribeCall, text: text, whole: whole)
    let unsubscribeSpans = callSpans(unsubscribeCall, text: text, whole: whole)
    var values = valueRanges(labelled, text: text, range: all)
    values += valueRanges(subscribeTo, text: text, range: all).filter { value in
      subscribeSpans.contains { $0.contains(value.location) }
    }
    values += valueRanges(unsubscribeFrom, text: text, range: all).filter { value in
      unsubscribeSpans.contains { $0.contains(value.location) }
    }
    values += valueRanges(entityCall, text: text, range: all)

    var literals: [(literal: String, offset: Int)] = []
    for value in values {
      for match in quoted.matches(in: text, range: value) {
        let literal = match.range(at: 1)
        literals.append((literal: whole.substring(with: literal), offset: literal.location))
      }
    }
    return literals
  }

  private static func valueRanges(_ expression: NSRegularExpression, text: String, range: NSRange) -> [NSRange] {
    expression.matches(in: text, range: range).map { $0.range(at: 1) }
  }

  /// The UTF-16 span from each match's opening parenthesis to its closing one.
  private static func callSpans(_ expression: NSRegularExpression, text: String, whole: NSString) -> [Range<Int>] {
    var spans: [Range<Int>] = []
    for match in expression.matches(in: text, range: NSRange(location: 0, length: whole.length)) {
      let open = match.range.location + match.range.length - 1
      spans.append(open..<closingParenthesis(whole, open: open))
    }
    return spans
  }

  private static func closingParenthesis(_ whole: NSString, open: Int) -> Int {
    var depth = 0
    for index in open..<whole.length {
      let unit = whole.character(at: index)
      if unit == 0x28 {
        depth += 1
      } else if unit == 0x29 {
        depth -= 1
        if depth == 0 {
          return index
        }
      }
    }
    return whole.length
  }
}

/// One docs snippet test file, read once. `code` is each line with comments removed and string contents blanked.
/// `depth` is the brace depth at the start of each line, so the lint can find the blocks around a line.
struct LintSource {
  let path: String
  let lines: [String]
  let code: [String]
  private let depth: [Int]

  init(path: String, text: String) {
    var lexer = LintLexer()
    let lines = text.components(separatedBy: "\n")
    var code: [String] = []
    var depth: [Int] = []
    for line in lines {
      depth.append(lexer.depth)
      code.append(lexer.code(of: line))
    }
    self.path = path
    self.lines = lines
    self.code = code
    self.depth = depth
  }

  init(url: URL) {
    // An unreadable file has no text here. The scanner reports it as a problem on line 0.
    self.init(path: url.path, text: (try? String(contentsOf: url, encoding: .utf8)) ?? "")
  }

  var folder: String {
    (path as NSString).deletingLastPathComponent
  }

  var fileName: String {
    (path as NSString).lastPathComponent
  }

  func line(at index: Int) -> String {
    lines.indices.contains(index) ? lines[index] : ""
  }

  /// Lines that open a block around `index`, innermost first. Empty at file scope.
  func openers(of index: Int) -> [Int] {
    guard depth.indices.contains(index) else {
      return []
    }
    var openers: [Int] = []
    var level = depth[index]
    var candidate = index - 1
    while level > 0, candidate >= 0 {
      if depth[candidate] < level {
        openers.append(candidate)
        level = depth[candidate]
      }
      candidate -= 1
    }
    return openers
  }

  func functionName(atLine index: Int) -> String? {
    guard code.indices.contains(index) else {
      return nil
    }
    return LintPattern.capture(LintPattern.functionDeclaration, group: 1, in: code[index])
  }

  /// The name of the function whose signature ends on `opener`, or on a line just above it at the same depth.
  func functionName(atOpener opener: Int) -> String? {
    for index in stride(from: opener, through: max(0, opener - 2), by: -1) where depth[index] == depth[opener] {
      if let name = functionName(atLine: index) {
        return name
      }
    }
    return nil
  }

  /// The reason of a `// lint: compile-only <reason>` line directly above the function that holds the line `marker`
  /// (0-based). `///` doc lines in between are skipped. `nil` when there is no such line or its reason is empty.
  func compileOnlyReason(aboveFunctionOf marker: Int) -> String? {
    guard let method = openers(of: marker).first(where: { functionName(atOpener: $0) != nil }) else {
      return nil
    }
    var index = method - 1
    while index >= 0, line(at: index).trimmingCharacters(in: .whitespaces).hasPrefix("///") {
      index -= 1
    }
    guard let reason = LintMarker(line: line(at: index)).compileOnlyReason, !reason.isEmpty else {
      return nil
    }
    return reason
  }

  func typeDeclaration(atOpener opener: Int) -> LintTypeDeclaration? {
    guard code.indices.contains(opener) else {
      return nil
    }
    let text = code[opener]
    let expression = LintPattern.typeDeclaration
    guard
      let kind = LintPattern.capture(expression, group: 1, in: text),
      let name = LintPattern.capture(expression, group: 2, in: text)
    else {
      return nil
    }
    let inheritance = LintPattern.capture(expression, group: 3, in: text) ?? ""
    return LintTypeDeclaration(kind: kind, name: name, inheritance: inheritance)
  }

  /// The lines of the block opened on `opener`: the following lines that are deeper than the opener.
  func blockBody(opener: Int) -> Range<Int> {
    var end = opener + 1
    while end < lines.count, depth[end] > depth[opener] {
      end += 1
    }
    return (opener + 1)..<end
  }

  /// The raw text of the body of the function `name`, or `nil` when this file has no such function.
  func methodBody(named name: String) -> String? {
    guard
      let declaration = (0..<code.count).first(where: { functionName(atLine: $0) == name }),
      let opener = (declaration..<code.count).first(where: { code[$0].contains("{") })
    else {
      return nil
    }
    return lines[blockBody(opener: opener)].joined(separator: "\n")
  }

  /// Whether a line of code is a control-flow block (`if`, `guard`, `else`, `for`, ...) or closes one.
  /// A block that is not control flow is a closure or a nested function.
  static func isControlFlow(_ code: String) -> Bool {
    let text = code.trimmingCharacters(in: .whitespaces)
    if text.hasPrefix("}") {
      return true
    }
    let word = String(text.prefix(while: { $0.isLetter }))
    let keywords: Set<String> = [
      "if", "guard", "else", "for", "while", "switch", "do", "repeat", "catch", "defer", "case", "default"
    ]
    return keywords.contains(word)
  }

  /// The type and function names declared on the given code lines.
  static func declaredNames(in code: ArraySlice<String>) -> [String] {
    code.compactMap { LintPattern.capture(LintPattern.declaredType, group: 1, in: $0) }
  }
}

/// The marker lint over the DocsSnippets folder. Static checks only: no keys and no network.
///
/// Errors (fail the test):
/// - L1 placement: a region sits in a `test_` method of an XCTestCase subclass, or at file scope in a
///   `*DocsSnippetDeclarations.swift` file. The one exception is a compile-only `import` region in a
///   `*DocsSnippetTests.swift` file.
/// - L2 an assertion call follows `snippet.end` in the same test. Escape: `// lint: asserted-via <helper>`.
/// - L3 a file-scope region is followed by `// lint: used-by <test>` (a test in the same folder that mentions a
///   declared name) or `// lint: compile-only <reason>`. `import` regions are compile-only.
/// - L4 no test code in the visible text.
/// - L5 no `try?` or `catch` unless the id is in ``errorHandlingIds``.
/// - L6 no `return` that belongs to the test, so it cannot skip the assertions.
/// - L7 no `XCTSkip` in a docs snippet test file, and no region in a method that XCTest does not run. Escape: a
///   `// lint: compile-only <reason>` line directly above that method (a `///` doc comment may sit in between).
/// - L8 every literal resource name is a literal in `Support/DocsResources*.swift`.
/// - S   the scanner's own marker problems.
///
/// Warnings: W1, a test method whose name does not contain the ids it holds.
/// Notes: an allowed error-handling id, and an `asserted-via` escape.
enum LintMarkers {
  /// Ids whose published sample text already contains `catch` or `try?`. The published text stays as it is.
  static let errorHandlingIds: Set<String> = [
    "download-file",
    "generate-file-download-url",
    "get-channel",
    "get-entity",
    "get-membership",
    "get-presence-state-decode-2",
    "get-relationship",
    "get-user",
    "on-message",
    "send-file"
  ]

  static let errorHandlingReason = "published sample handles a decoding or file error on purpose"

  static let declarationsSuffix = "DocsSnippetDeclarations.swift"
  /// The test file that may hold one compile-only `import` region at file scope (L1 exception).
  static let testsSuffix = "DocsSnippetTests.swift"
  /// A whole-file fixture that is never compiled, so the file-scope placement rules (L1, L3) do not apply to it.
  static let fixtureSuffix = ".swift.txt"

  /// Tokens that must not appear in a region's lines (L4).
  static let testOnlyTokens = [
    "XCT", "expectation", "wait(for", "docsClient", "docsLiveCopy", "docsAssertRecorded", "docsEventually",
    "docsSettled", "docsWaitUntil", "docsPause", "docsExpectConnected", "docsSetUp", "docsCleanUpAfterTest",
    "DocsResources", "DocsEnvironment", "recorder"
  ]

  /// Calls that count as an assertion after a region (L2).
  static let assertionTokens = [
    "XCTAssert", "XCTFail", "XCTUnwrap", "docsAssertRecorded", "docsEventually", "docsSettled", "wait(for:"
  ]

  /// Lints `files`, the docs snippet test files, against `resourceLiterals`, the literal names the resource lists contain.
  /// Returns every finding, sorted by file and line.
  static func lint(files: [URL], resourceLiterals: Set<String>) -> [LintFinding] {
    let parsed = files.map { ParsedFile(url: $0) }
    let peers = parsed.map(\.source)
    var findings: [LintFinding] = []
    for file in parsed {
      var linter = RegionLinter(source: file.source, peers: peers, literals: resourceLiterals)
      linter.run(regions: file.regions, problems: file.problems)
      findings += linter.findings
    }
    return findings.sorted { ($0.file, $0.line) < ($1.file, $1.line) }
  }

  /// The literal names in `Support/DocsResources*.swift`, the lists the janitor cleans.
  static func resourceLiterals() -> Set<String> {
    let support = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .appendingPathComponent("Support", isDirectory: true)
    let names = (try? FileManager.default.contentsOfDirectory(atPath: support.path)) ?? []
    var literals: Set<String> = []
    for name in names where name.hasPrefix("DocsResources") && name.hasSuffix(".swift") {
      let text = (try? String(contentsOf: support.appendingPathComponent(name), encoding: .utf8)) ?? ""
      literals.formUnion(LiteralSearch.quotedLiterals(in: text))
    }
    return literals
  }
}

/// The lines between a start marker and its end marker, as a 0-based range.
private func regionLines(marker: Int, end: Int) -> Range<Int> {
  (marker + 1)..<max(marker + 1, end)
}

/// One docs snippet test file with its scan result.
private struct ParsedFile {
  let source: LintSource
  let regions: [SnippetRegion]
  let problems: [SnippetProblem]

  init(url: URL) {
    let scan = SnippetScan.scan(fileURL: url)
    source = LintSource(url: url)
    regions = scan.regions
    problems = scan.problems
  }
}

/// Checks the regions of one file. `peers` holds every docs snippet test file, for `used-by` lookups.
private struct RegionLinter {
  let source: LintSource
  let peers: [LintSource]
  let literals: Set<String>
  private(set) var findings: [LintFinding] = []

  init(source: LintSource, peers: [LintSource], literals: Set<String>) {
    self.source = source
    self.peers = peers
    self.literals = literals
  }

  mutating func run(regions: [SnippetRegion], problems: [SnippetProblem]) {
    for problem in problems {
      add(.error, "S", problem.line, problem.message)
    }
    for region in regions {
      check(region)
    }
    for (index, line) in source.lines.enumerated() where line.contains("XCTSkip") {
      add(.error, "L7", index + 1, "XCTSkip in a docs snippet test file: a skipped test proves nothing")
    }
  }

  private mutating func add(_ severity: LintSeverity, _ rule: String, _ line: Int, _ message: String) {
    findings.append(LintFinding(severity: severity, rule: rule, file: source.path, line: line, message: message))
  }

  private mutating func check(_ region: SnippetRegion) {
    let marker = region.startLine - 1
    let end = region.endLine - 1
    if source.openers(of: marker).isEmpty {
      checkFileScope(region, marker: marker, end: end)
    } else {
      checkInsideFunction(region, marker: marker, end: end)
    }
  }

  // MARK: File scope

  private mutating func checkFileScope(_ region: SnippetRegion, marker: Int, end: Int) {
    if source.fileName.hasSuffix(LintMarkers.fixtureSuffix) {
      checkRegionText(region, marker: marker, end: end)
      return
    }
    guard source.fileName.hasSuffix(LintMarkers.declarationsSuffix) || allowsImportRegion(region, end: end) else {
      add(
        .error, "L1", region.startLine,
        "snippet.\(region.id) is at file scope in \(source.fileName); only *\(LintMarkers.declarationsSuffix) "
          + "may hold file-scope regions (L1)"
      )
      return
    }
    checkRegionText(region, marker: marker, end: end)
    checkFileScopeMarker(region, marker: marker, end: end)
  }

  /// The `import` region of a `*DocsSnippetTests.swift` file may sit at file scope when it is compile-only.
  private func allowsImportRegion(_ region: SnippetRegion, end: Int) -> Bool {
    region.id == "import"
      && source.fileName.hasSuffix(LintMarkers.testsSuffix)
      && LintMarker(line: source.line(at: end + 1)).isCompileOnly
  }

  private mutating func checkFileScopeMarker(_ region: SnippetRegion, marker: Int, end: Int) {
    let next = end + 1
    switch LintMarker(line: source.line(at: next)) {
    case .compileOnly(let reason):
      if reason.isEmpty {
        add(.error, "L3", next + 1, "compile-only needs a reason (L3)")
      }
    case .usedBy(let test):
      checkUsedBy(region, test: test, marker: marker, end: end, line: next + 1)
    case .none, .assertedVia:
      add(
        .error, "L3", next + 1,
        "file-scope snippet.\(region.id) needs `// lint: used-by <test>` or `// lint: compile-only <reason>` (L3)"
      )
    }
  }

  private mutating func checkUsedBy(_ region: SnippetRegion, test: String, marker: Int, end: Int, line: Int) {
    let body = source.code[regionLines(marker: marker, end: end)]
    let hasImport = body.contains { $0.trimmingCharacters(in: .whitespaces).hasPrefix("import ") }
    let declared = LintSource.declaredNames(in: body)
    guard !hasImport else {
      add(.error, "L3", line, "snippet.\(region.id) imports: import regions use compile-only (L3)")
      return
    }
    guard !declared.isEmpty else {
      add(.error, "L3", line, "used-by \(test): snippet.\(region.id) declares no type or function; use compile-only (L3)")
      return
    }
    guard test.hasPrefix("test_") else {
      add(.error, "L3", line, "used-by \(test): the name must be a test_ method (L3)")
      return
    }
    let sameFolder = peers.filter { $0.folder == source.folder }
    guard let testBody = sameFolder.lazy.compactMap({ $0.methodBody(named: test) }).first else {
      add(.error, "L3", line, "used-by \(test): no test_ method of that name in \(source.folder) (L3)")
      return
    }
    let mentioned = declared.filter { LintPattern.matches(LintPattern.word($0), testBody) }
    if mentioned.isEmpty {
      add(.error, "L3", line, "used-by \(test) mentions none of \(declared.joined(separator: ", ")) (L3)")
    }
  }

  // MARK: Inside a function

  private mutating func checkInsideFunction(_ region: SnippetRegion, marker: Int, end: Int) {
    let chain = source.openers(of: marker)
    guard
      let method = chain.first(where: { source.functionName(atOpener: $0) != nil }),
      let name = source.functionName(atOpener: method)
    else {
      add(.error, "L1", region.startLine, "snippet.\(region.id) is not inside a func (L1)")
      return
    }
    checkRegionText(region, marker: marker, end: end)
    checkReturns(region, marker: marker, end: end)
    guard name.hasPrefix("test_") else {
      if source.compileOnlyReason(aboveFunctionOf: marker) == nil {
        add(.error, "L7", region.startLine, "snippet.\(region.id) is in \(name), which XCTest does not run")
      }
      return
    }
    if !chain.contains(where: { source.typeDeclaration(atOpener: $0)?.isXCTestCaseClass == true }) {
      add(.error, "L1", region.startLine, "snippet.\(region.id) is in \(name), outside an XCTestCase subclass (L1)")
    }
    checkAssertion(region, end: end, method: method, name: name)
    checkName(region, method: name)
  }

  /// L2: an assertion call after `snippet.end`, before the method ends.
  private mutating func checkAssertion(_ region: SnippetRegion, end: Int, method: Int, name: String) {
    if case .assertedVia(let helper) = LintMarker(line: source.line(at: end + 1)) {
      add(.note, "L2", region.endLine + 1, "snippet.\(region.id) is asserted via \(helper) (escape)")
      return
    }
    let methodEnd = source.blockBody(opener: method).upperBound
    let following = (end + 1)..<max(end + 1, methodEnd)
    let asserted = following.contains { index in
      LintMarkers.assertionTokens.contains { source.code[index].contains($0) }
    }
    guard !asserted else {
      return
    }
    add(.error, "L2", region.endLine, "no assertion after snippet.\(region.id) in \(name)")
  }

  /// W1: the test name should carry the ids it holds, so `--filter` finds them.
  private mutating func checkName(_ region: SnippetRegion, method name: String) {
    guard !LintPattern.normalized(name).contains(LintPattern.normalized(region.id)) else {
      return
    }
    add(.warning, "W1", region.startLine, "test \(name) does not name snippet.\(region.id) (warning)")
  }

  /// L6: a `return` that is not inside a closure or nested function of the region.
  private mutating func checkReturns(_ region: SnippetRegion, marker: Int, end: Int) {
    for index in regionLines(marker: marker, end: end) {
      guard LintPattern.matches(LintPattern.returnKeyword, source.code[index]) else {
        continue
      }
      guard isInsideClosure(index, marker: marker) == false else {
        continue
      }
      add(.error, "L6", index + 1, "return in snippet.\(region.id) belongs to the test and can skip its assertions")
    }
  }

  private func isInsideClosure(_ index: Int, marker: Int) -> Bool {
    for opener in source.openers(of: index) {
      guard opener > marker else {
        return false
      }
      if !LintSource.isControlFlow(source.code[opener]) {
        return true
      }
    }
    return false
  }

  // MARK: Visible text

  private mutating func checkRegionText(_ region: SnippetRegion, marker: Int, end: Int) {
    let lines = regionLines(marker: marker, end: end)
    checkTestTokens(region, lines)
    checkErrorHandling(region, lines)
    checkLiterals(region, lines)
  }

  /// L4: no test code in the region's lines.
  private mutating func checkTestTokens(_ region: SnippetRegion, _ lines: Range<Int>) {
    for index in lines {
      guard let token = LintMarkers.testOnlyTokens.first(where: { source.lines[index].contains($0) }) else {
        continue
      }
      add(.error, "L4", index + 1, "test code `\(token)` in the visible text of snippet.\(region.id)")
    }
  }

  /// L5: no `try?` or `catch`, except for the allow-listed ids, which only get a note.
  private mutating func checkErrorHandling(_ region: SnippetRegion, _ lines: Range<Int>) {
    for index in lines {
      let text = source.lines[index]
      guard text.contains("try?") || LintPattern.matches(LintPattern.catchKeyword, text) else {
        continue
      }
      if LintMarkers.errorHandlingIds.contains(region.id) {
        add(.note, "L5", index + 1, "snippet.\(region.id) handles an error: \(LintMarkers.errorHandlingReason)")
      } else {
        add(.error, "L5", index + 1, "snippet.\(region.id) swallows an error (try? or catch) in visible text")
      }
    }
  }

  /// L8: every resource literal named by a label or entity call is listed in `Support/DocsResources*.swift`.
  private mutating func checkLiterals(_ region: SnippetRegion, _ lines: Range<Int>) {
    let texts = lines.map { source.lines[$0] }
    let joined = texts.joined(separator: "\n")
    var starts: [Int] = []
    var position = 0
    for text in texts {
      starts.append(position)
      position += text.utf16.count + 1
    }
    for (literal, offset) in LiteralSearch.labelledLiterals(in: joined) where !literals.contains(literal) {
      let index = lines.lowerBound + (starts.lastIndex { $0 <= offset } ?? 0)
      add(.error, "L8", index + 1, "literal \"\(literal)\" is not listed in Support/DocsResources*.swift")
    }
  }
}

/// Turns source lines into code lines: comments removed, string contents blanked, braces counted.
/// Good enough for the lint's block structure. It does not model interpolation inside strings.
private struct LintLexer {
  private(set) var depth = 0
  private var inBlockComment = false
  private var inMultiline = false
  private var inString = false

  mutating func code(of line: String) -> String {
    let chars = Array(line)
    var out = ""
    var index = 0
    while index < chars.count {
      if startsLineComment(chars, at: index) {
        break
      }
      index = step(chars, at: index, into: &out)
    }
    // A single-line string literal ends at the end of its line.
    inString = false
    return out
  }

  /// A `//` outside any string or block comment: the rest of the line is a comment.
  private func startsLineComment(_ chars: [Character], at index: Int) -> Bool {
    !inBlockComment && !inMultiline && !inString && chars[index] == "/" && index + 1 < chars.count
      && chars[index + 1] == "/"
  }

  /// Consumes one character or token at `index`, appends its code to `out`, and returns the next index.
  private mutating func step(_ chars: [Character], at index: Int, into out: inout String) -> Int {
    if inBlockComment {
      return blockCommentStep(chars, at: index)
    }
    if inMultiline {
      return multilineStep(chars, at: index, into: &out)
    }
    if inString {
      return stringStep(chars, at: index, into: &out)
    }
    return codeStep(chars, at: index, into: &out)
  }

  private mutating func blockCommentStep(_ chars: [Character], at index: Int) -> Int {
    if chars[index] == "*", index + 1 < chars.count, chars[index + 1] == "/" {
      inBlockComment = false
      return index + 2
    }
    return index + 1
  }

  private mutating func multilineStep(_ chars: [Character], at index: Int, into out: inout String) -> Int {
    if isTripleQuote(chars, at: index) {
      inMultiline = false
      out += "\"\"\""
      return index + 3
    }
    let escaped = chars[index] == "\\"
    out += escaped ? "  " : " "
    return index + (escaped ? 2 : 1)
  }

  private mutating func stringStep(_ chars: [Character], at index: Int, into out: inout String) -> Int {
    switch chars[index] {
    case "\\":
      out += "  "
      return index + 2
    case "\"":
      inString = false
      out += "\""
      return index + 1
    default:
      out += " "
      return index + 1
    }
  }

  private mutating func codeStep(_ chars: [Character], at index: Int, into out: inout String) -> Int {
    let char = chars[index]
    let next: Character? = index + 1 < chars.count ? chars[index + 1] : nil
    switch char {
    case "/" where next == "*":
      inBlockComment = true
      return index + 2
    case "\"":
      if isTripleQuote(chars, at: index) {
        inMultiline = true
        out += "\"\"\""
        return index + 3
      }
      inString = true
      out += "\""
      return index + 1
    case "{":
      depth += 1
    case "}":
      depth -= 1
    default:
      break
    }
    out.append(char)
    return index + 1
  }

  private func isTripleQuote(_ chars: [Character], at index: Int) -> Bool {
    index + 2 < chars.count && chars[index + 1] == "\"" && chars[index + 2] == "\""
  }
}

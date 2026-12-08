//
//  DocsSnippetToolsTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import XCTest

/// Offline checks of the docs snippet tooling. No keys and no network.
final class DocsSnippetToolsTests: XCTestCase {
  /// The Swift port of the docs extractor must return exactly what the TypeScript `extractSnippets` returned
  /// for each fixture. The fixture is the oracle here: its `expected` values come from the docs repo, not from this port.
  func test_ExtractorPort_MatchesDocsExtractorOnEveryFixture_ReturnsIdenticalLines() throws {
    // Arrange
    let fixtureURL = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()
      .appendingPathComponent("Fixtures")
      .appendingPathComponent("extractor-fixtures.json")
    let data = try Data(contentsOf: fixtureURL)
    let fixtures = try JSONDecoder().decode(ExtractorFixtures.self, from: data)

    // Act
    for fixture in fixtures.cases {
      let lines = SnippetExtractor.extractSnippets(fixture.text, ids: fixture.ids, prefixes: fixture.prefixes)

      // Assert
      XCTAssertEqual(lines, fixture.expected, "extractor case \"\(fixture.name)\" differs from the docs extractor")
    }
  }

  /// Each defect must be reported on its line. The clean file must produce no problems and one region.
  func test_SnippetScan_BrokenFixtures_ReportEveryDefect() throws {
    // Arrange
    let directory = FileManager.default.temporaryDirectory
      .appendingPathComponent("SnippetScanDefects-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }

    let defects = [
      SnippetDefect(name: "nested.swift", line: 3, fragment: "cannot nest", text: """
      // snippet.outer
      let a = 1
      // snippet.inner
      let b = 2
      // snippet.end
      """),
      SnippetDefect(name: "missing-end.swift", line: 1, fragment: "no snippet.end", text: """
      // snippet.open
      let a = 1
      """),
      SnippetDefect(name: "hide-without-show.swift", line: 3, fragment: "no later snippet.show", text: """
      // snippet.hidden
      let a = 1
      // snippet.hide
      let secret = 1
      // snippet.end
      """),
      SnippetDefect(name: "hidden-too-long.swift", line: 3, fragment: "limit is 3", text: """
      // snippet.long
      let a = 1
      // snippet.hide
      let b = 2
      let c = 3
      let d = 4
      let e = 5
      // snippet.show
      // snippet.end
      """),
      SnippetDefect(name: "duplicate-id.swift", line: 4, fragment: "duplicate snippet id", text: """
      // snippet.dup
      let a = 1
      // snippet.end
      // snippet.dup
      let b = 2
      // snippet.end
      """),
      SnippetDefect(name: "empty-region.swift", line: 1, fragment: "is empty", text: """
      // snippet.empty
      // snippet.end
      """),
      SnippetDefect(name: "stray-end.swift", line: 1, fragment: "no open region", text: """
      // snippet.end
      """),
      SnippetDefect(name: "malformed-no-space.swift", line: 1, fragment: "malformed snippet marker", text: """
      //snippet.x
      let a = 1
      """),
      SnippetDefect(name: "malformed-character.swift", line: 1, fragment: "malformed snippet marker", text: """
      // snippet.bad!id
      let a = 1
      """),
      SnippetDefect(name: "malformed-trailing-text.swift", line: 1, fragment: "malformed snippet marker", text: """
      // snippet.x trailing text
      let a = 1
      """),
      SnippetDefect(name: "malformed-empty-id.swift", line: 1, fragment: "malformed snippet marker", text: """
      // snippet.
      let a = 1
      """)
    ]
    for defect in defects {
      try defect.text.write(to: directory.appendingPathComponent(defect.name), atomically: true, encoding: .utf8)
    }
    let cleanText = """
    import Foundation

    func test_Clean_Scenario() {
      // snippet.fetch-message-history-end
      let a = 1
      // snippet.hide
      let secret = 1
      // snippet.show
      // snippet.end
    }
    """
    try cleanText.write(to: directory.appendingPathComponent("clean.swift"), atomically: true, encoding: .utf8)

    // Act and Assert
    for defect in defects {
      let (_, problems) = SnippetScan.scan(fileURL: directory.appendingPathComponent(defect.name))
      XCTAssertTrue(
        problems.contains { $0.line == defect.line && $0.message.contains(defect.fragment) },
        "\(defect.name) should report line \(defect.line) containing \"\(defect.fragment)\", got \(problems)"
      )
    }

    let (cleanRegions, cleanProblems) = SnippetScan.scan(fileURL: directory.appendingPathComponent("clean.swift"))
    XCTAssertEqual(cleanProblems, [])
    XCTAssertEqual(cleanRegions.map(\.id), ["fetch-message-history-end"])
    XCTAssertEqual(cleanRegions.first?.startLine, 4)
    XCTAssertEqual(cleanRegions.first?.endLine, 9)
    XCTAssertEqual(cleanRegions.first?.enclosingTest, "test_Clean_Scenario")
  }

  /// Every DocsSnippets file outside `Support/` and `Offline/` must pass the strict marker scan.
  func test_SnippetScan_TierFiles_HaveNoMarkerProblems() {
    // Arrange
    let files = SnippetScan.tierFiles()

    // Act
    var problems: [String] = []
    for file in files {
      let (_, found) = SnippetScan.scan(fileURL: file)
      problems += found.map { "\($0.file):\($0.line) \($0.message)" }
    }

    // Assert
    XCTAssertTrue(
      problems.isEmpty,
      "marker problems in \(files.count) tier files:\n" + problems.joined(separator: "\n")
    )
  }

  /// Every ported golden must be found in exactly one listed file, with the same bytes as the docs show.
  /// Ids of old paths with no listed file are "not ported yet". They fail only when `LIVE_EQUIVALENCE_STRICT=1`.
  func test_Equivalence_PortedSnippets_MatchTheirGoldens() throws {
    // Arrange
    let docsSnippetsURL = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()
      .deletingLastPathComponent()
    let repoRoot = docsSnippetsURL
      .deletingLastPathComponent()  // PubNubIntegrationTests
      .deletingLastPathComponent()  // Tests
      .deletingLastPathComponent()  // repository root
    let goldens = try JSONDecoder().decode(
      [String: [String: String]].self,
      from: Data(contentsOf: docsSnippetsURL.appendingPathComponent("Offline/Fixtures/goldens.json"))
    )
    let repoint = try JSONDecoder().decode(
      [String: [String]].self,
      from: Data(contentsOf: docsSnippetsURL.appendingPathComponent("repoint.json"))
    )
    let approvals = try JSONDecoder().decode(
      NewSnippetApprovals.self,
      from: Data(contentsOf: docsSnippetsURL.appendingPathComponent("Offline/Fixtures/new-snippets.json"))
    )
    let approvedChanges = try JSONDecoder().decode(
      ApprovedTextChanges.self,
      from: Data(contentsOf: docsSnippetsURL.appendingPathComponent("Offline/Fixtures/approved-changes.json"))
    ).changes
    let strict = ProcessInfo.processInfo.environment["LIVE_EQUIVALENCE_STRICT"] == "1"

    // Act
    let missingEntries = goldens.keys.sorted().filter { repoint[$0] == nil }
    let ported = try portedFailures(
      goldens: goldens,
      repoint: repoint,
      changes: approvedChanges,
      repoRoot: repoRoot,
      strict: strict
    )
    let unexplained = unexplainedRegionFailures(goldens: goldens, repoint: repoint, approvals: approvals, repoRoot: repoRoot)
    let failures = missingEntries.map { "repoint.json has no entry for \($0)" } + ported.failures + unexplained

    // Assert
    let totalGoldens = goldens.values.reduce(0) { $0 + $1.count }
    print("Golden ids checked against ported text: \(ported.checked) of \(totalGoldens)")
    print("Golden ids not ported yet: \(ported.notPorted)")
    XCTAssertTrue(failures.isEmpty, failures.joined(separator: "\n"))
  }

  /// An approved change is applied to the golden when its `from` text occurs exactly once. A `from` that is not in
  /// the golden must fail with a message that names the change.
  func test_ApprovedChanges_ApplyToGolden_OnlyWhenFromOccursOnce() throws {
    // Arrange
    let golden = "// Reconnets to a stopped subscription\npubnub.reconnect()"
    let applied = ApprovedTextChange(
      path: "Snippets/Misc/misc.swift",
      id: "pubnub-reconnect",
      from: "Reconnets",
      to: "Reconnects",
      date: "2026-12-07",
      approvedBy: "user"
    )
    let missing = ApprovedTextChange(
      path: "Snippets/Misc/misc.swift",
      id: "pubnub-reconnect",
      from: "Modyfing",
      to: "Modifying",
      date: "2026-12-07",
      approvedBy: "user"
    )

    // Act
    let result = try applyApprovedChanges([applied], path: applied.path, id: applied.id, to: golden)

    // Assert
    XCTAssertEqual(result, "// Reconnects to a stopped subscription\npubnub.reconnect()")
    XCTAssertThrowsError(try applyApprovedChanges([missing], path: missing.path, id: missing.id, to: golden)) { error in
      XCTAssertTrue(
        "\(error)".contains("Modyfing") && "\(error)".contains("occurs 0 times"),
        "a missing from text must name the change, got \(error)"
      )
    }
  }

  /// The marker lint must pass on every tier file. Warnings and notes are printed, errors fail the test.
  func test_LintMarkers_TierFiles_HaveNoViolations() {
    // Arrange
    let files = SnippetScan.tierFiles()
    let literals = LintMarkers.resourceLiterals()

    // Act
    let findings = LintMarkers.lint(files: files, resourceLiterals: literals)
    let errors = findings.filter { $0.severity == .error }

    // Assert
    for finding in findings where finding.severity != .error {
      print(finding)
    }
    XCTAssertTrue(
      errors.isEmpty,
      "\(errors.count) marker lint errors in \(files.count) tier files:\n" + errors.map(\.description).joined(separator: "\n")
    )
  }

  /// Each rule must fire on its broken fixture, and the clean fixture must produce no findings at all.
  func test_LintMarkers_BrokenFixtures_ReportEveryRule() throws {
    // Arrange
    let directory = FileManager.default.temporaryDirectory
      .appendingPathComponent("LintMarkersDefects-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    for fixture in LintFixture.all {
      try fixture.text.write(to: directory.appendingPathComponent(fixture.name), atomically: true, encoding: .utf8)
    }
    let files = LintFixture.all.map { directory.appendingPathComponent($0.name) }

    // Act
    let findings = LintMarkers.lint(files: files, resourceLiterals: ["my-channel"])

    // Assert
    for fixture in LintFixture.all {
      let reported = findings.filter { $0.file.hasSuffix("/" + fixture.name) }
      guard let rule = fixture.rule else {
        XCTAssertEqual(reported, [], "\(fixture.name) is clean and must have no findings")
        continue
      }
      XCTAssertTrue(
        reported.contains { $0.rule == rule },
        "\(fixture.name) should report \(rule), got:\n" + reported.map(\.description).joined(separator: "\n")
      )
    }
  }

  /// `coverage.json` must match what the tier generates. With `LIVE_MANIFEST_WRITE=1` the file is written and the test passes.
  func test_Manifest_CoverageJson_MatchesTheTier() throws {
    // Arrange
    let exceptions = try DocsManifest.loadExceptions()
    let generated = DocsManifest.render(DocsManifest.generate(files: SnippetScan.tierFiles(), exceptions: exceptions))
    let writeMode = ProcessInfo.processInfo.environment["LIVE_MANIFEST_WRITE"] == "1"

    // Act
    if writeMode {
      try generated.write(to: DocsManifest.coverageURL, atomically: true, encoding: .utf8)
    }
    let committed = (try? String(contentsOf: DocsManifest.coverageURL, encoding: .utf8)) ?? ""

    // Assert
    XCTAssertTrue(writeMode || committed == generated, "coverage.json is stale, run with LIVE_MANIFEST_WRITE=1")
  }

  /// Every exception needs a reason, and must name a region that exists in the tier.
  func test_Manifest_SnippetExceptions_EntriesHaveReasonAndExistingRegion() throws {
    // Arrange
    let exceptions = try DocsManifest.loadExceptions()
    var regions: Set<String> = []
    for file in SnippetScan.tierFiles() {
      let relative = DocsManifest.relativePath(file.path)
      for region in SnippetScan.scan(fileURL: file).regions {
        regions.insert(DocsManifest.key(file: relative, id: region.id))
      }
    }

    // Act
    let problems = exceptions.compactMap { exception -> String? in
      let key = DocsManifest.key(file: exception.file, id: exception.id)
      if exception.reason.trimmingCharacters(in: .whitespaces).isEmpty {
        return "\(key) has no reason"
      }
      return regions.contains(key) ? nil : "\(key) names no region in the tier"
    }

    // Assert
    XCTAssertTrue(problems.isEmpty, problems.joined(separator: "\n"))
  }

  /// Every XCTestCase subclass under DocsSnippets (outside Support) is in exactly one group of `groups.json`
  /// and in the `skippedTests` of the integration plan. Every class named in `groups.json` must exist.
  func test_Groups_EveryDocsTestClass_IsInExactlyOneGroupAndSkippedByTheIntegrationPlan() throws {
    // Arrange
    let groupsData = try Data(contentsOf: DocsManifest.root.appendingPathComponent("groups.json"))
    let planURL = DocsManifest.root.deletingLastPathComponent().appendingPathComponent("PubNubIntegration.xctestplan")
    let planData = try Data(contentsOf: planURL)
    let groupedNames = try groupedClassNames(in: groupsData)
    let skipped = try skippedTests(in: planData)
    let files = docsSwiftFiles()
    let declared = Set(files.flatMap { LintPattern.allCaptures(classDeclaration, in: $0.text) })
    let testClasses = Set(files.filter { !$0.inSupport }.flatMap {
      LintPattern.allCaptures(testClassDeclaration, in: $0.text)
    })
    var counts: [String: Int] = [:]
    for name in groupedNames {
      counts[name, default: 0] += 1
    }

    // Act
    var problems: [String] = []
    for name in testClasses.sorted() {
      let count = counts[name] ?? 0
      if count != 1 {
        problems.append("\(name) is in \(count) groups of groups.json, it must be in exactly one")
      }
      if !skipped.contains(name) {
        problems.append("\(name) is not in skippedTests of PubNubIntegration.xctestplan")
      }
    }
    for (name, count) in counts.sorted(by: { $0.key < $1.key }) {
      if count > 1 {
        problems.append("\(name) is listed \(count) times in groups.json")
      }
      if !declared.contains(name) {
        problems.append("groups.json names \(name), which no DocsSnippets file declares")
      }
    }

    // Assert
    XCTAssertTrue(problems.isEmpty, "group and plan problems:\n" + problems.joined(separator: "\n"))
  }

  /// The `group` input of the live workflow must list `all` and then every group of `groups.json`, in file order.
  func test_LiveWorkflow_GroupOptions_MatchGroupsFile() throws {
    // Arrange
    let repositoryRoot = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent()
    let workflow = try String(
      contentsOf: repositoryRoot.appendingPathComponent(".github/workflows/live-integration.yml"),
      encoding: .utf8
    )
    let groupsJSON = try String(
      contentsOf: DocsManifest.root.appendingPathComponent("groups.json"),
      encoding: .utf8
    )
    let lines = workflow.components(separatedBy: "\n")
    let groupInput = try XCTUnwrap(lines.firstIndex { $0 == "      group:" })
    let optionsKey = try XCTUnwrap(lines[groupInput...].firstIndex {
      $0.trimmingCharacters(in: .whitespaces) == "options:"
    })

    // Act
    let options = lines[(optionsKey + 1)...]
      .prefix { $0.trimmingCharacters(in: .whitespaces).hasPrefix("- ") }
      .map { String($0.trimmingCharacters(in: .whitespaces).dropFirst(2)) }
    let groupsStart = try XCTUnwrap(groupsJSON.range(of: "\"groups\": {"))
    let groupsEnd = try XCTUnwrap(groupsJSON.range(of: "\"offline\""))
    let groupsSection = String(groupsJSON[groupsStart.upperBound..<groupsEnd.lowerBound])
    let expression = try NSRegularExpression(pattern: #""([^"]+)"\s*:\s*\["#)
    let names = expression.matches(in: groupsSection, range: NSRange(groupsSection.startIndex..., in: groupsSection))
      .compactMap { match in Range(match.range(at: 1), in: groupsSection).map { String(groupsSection[$0]) } }

    // Assert
    XCTAssertFalse(names.isEmpty, "no group names found in groups.json")
    XCTAssertEqual(options, ["all"] + names)
  }
}

/// One fixture of ``DocsSnippetToolsTests/test_LintMarkers_BrokenFixtures_ReportEveryRule()``. `rule` is the rule
/// that must fire, or `nil` for the clean file.
private struct LintFixture {
  let name: String
  let rule: String?
  let text: String

  static let all: [LintFixture] = [
    LintFixture(name: "FileScope.swift.txt", rule: nil, text: """
    // snippet.fixture-region
    let value = 1
    // snippet.end
    """),
    LintFixture(name: "Placement.swift", rule: "L1", text: """
    import Foundation

    // snippet.loose-region
    let value = 1
    // snippet.end
    """),
    LintFixture(name: "ImportDocsSnippetTests.swift", rule: nil, text: """
    import Foundation

    // snippet.import
    import PubNubSDK

    // snippet.end
    // lint: compile-only the sample's import, compiled with the test target

    import XCTest
    """),
    LintFixture(name: "ImportLooseDocsSnippetTests.swift", rule: "L1", text: """
    import XCTest

    // snippet.import
    import PubNubSDK

    // snippet.end
    """),
    LintFixture(name: "Assertion.swift", rule: "L2", text: """
    import XCTest

    final class AssertionTests: XCTestCase {
      func test_PublishRegion_NoAssertion_IsReported() {
        // snippet.publish-region
        let value = 1
        print(value)
        // snippet.end
      }
    }
    """),
    LintFixture(name: "WidgetDocsSnippetDeclarations.swift", rule: "L3", text: """
    import Foundation

    // snippet.widget-type
    struct Widget {
      let size = 1
    }
    // snippet.end
    """),
    LintFixture(name: "TestCode.swift", rule: "L4", text: """
    import XCTest

    final class TestCodeTests: XCTestCase {
      func test_PublishCheck_VisibleAssertion_IsReported() {
        // snippet.publish-check
        XCTAssertEqual(1, 1)
        // snippet.end
        XCTAssertEqual(2, 2)
      }
    }
    """),
    LintFixture(name: "Swallow.swift", rule: "L5", text: """
    import XCTest

    final class SwallowTests: XCTestCase {
      func test_DecodeValue_SwallowedError_IsReported() {
        // snippet.decode-value
        let value = try? decode()
        // snippet.end
        XCTAssertNil(value)
      }
    }
    """),
    LintFixture(name: "EarlyReturn.swift", rule: "L6", text: """
    import XCTest

    final class EarlyReturnTests: XCTestCase {
      func test_StepOne_EarlyReturn_IsReported() {
        // snippet.step-one
        let value = 1
        return
        // snippet.end
        XCTAssertEqual(value, 1)
      }
    }
    """),
    LintFixture(name: "Skipped.swift", rule: "L7", text: """
    import XCTest

    final class SkippedTests: XCTestCase {
      func test_StepOne_Skipped_IsReported() throws {
        throw XCTSkip("not yet")
      }

      func xtest_StepTwo_Renamed_IsReported() {
        // snippet.step-two
        let value = 1
        // snippet.end
        XCTAssertEqual(value, 1)
      }
    }
    """),
    LintFixture(name: "Literals.swift", rule: "L8", text: """
    import XCTest

    final class LiteralTests: XCTestCase {
      func test_PublishLiteral_UnlistedChannel_IsReported() {
        // snippet.unlisted-literal
        let config = Config(channel: "unlisted-channel")
        // snippet.end
        XCTAssertNotNil(config)
      }
    }
    """),
    LintFixture(name: "NameWarning.swift", rule: "W1", text: """
    import XCTest

    final class NameWarningTests: XCTestCase {
      func test_SomethingElse_IsAsserted() {
        // snippet.publish-dictionary
        let value = 1
        // snippet.end
        XCTAssertEqual(value, 1)
      }
    }
    """),
    LintFixture(name: "CompileOnlyMarked.swift", rule: nil, text: """
    import XCTest

    final class CompileOnlyMarked: XCTestCase {
      // lint: compile-only builds its own client and makes a network call
      /// Compile-only: nothing runs this helper.
      private func compileOnlyHelper() {
        // snippet.compile-only-helper
        let value = 1
        print(value)
        // snippet.end
      }
    }
    """),
    LintFixture(name: "CompileOnlyUnmarked.swift", rule: "L7", text: """
    import XCTest

    final class CompileOnlyUnmarked: XCTestCase {
      /// Compile-only: nothing runs this helper.
      private func compileOnlyHelper() {
        // snippet.compile-only-helper
        let value = 1
        print(value)
        // snippet.end
      }
    }
    """),
    LintFixture(name: "CompileOnlyEmptyReason.swift", rule: "L7", text: """
    import XCTest

    final class CompileOnlyEmptyReason: XCTestCase {
      // lint: compile-only
      /// Compile-only: nothing runs this helper.
      private func compileOnlyHelper() {
        // snippet.compile-only-helper
        let value = 1
        print(value)
        // snippet.end
      }
    }
    """),
    LintFixture(name: "CleanDocsSnippetTests.swift", rule: nil, text: """
    import XCTest

    final class CleanDocsSnippetTests: XCTestCase {
      func test_PublishMessage_ListedChannel_IsAsserted() {
        // snippet.publish-message
        let config = Config(channel: "my-channel")
        print(config)
        // snippet.end
        XCTAssertNotNil(config)
      }
    }
    """)
  ]
}

/// A `.swift` file under DocsSnippets, with its path relative to that folder.
private struct DocsSwiftFile {
  let path: String
  let text: String
  let inSupport: Bool
}

private let classDeclaration = LintPattern.compile(#"\bclass\s+([A-Za-z_][A-Za-z0-9_]*)"#)
private let testClassDeclaration = LintPattern.compile(
  #"\bclass\s+([A-Za-z_][A-Za-z0-9_]*)\s*:[^{\n]*\bXCTestCase\b"#
)

private func docsSwiftFiles() -> [DocsSwiftFile] {
  guard let enumerator = FileManager.default.enumerator(at: DocsManifest.root, includingPropertiesForKeys: nil) else {
    return []
  }
  var files: [DocsSwiftFile] = []
  for case let url as URL in enumerator where url.pathExtension == "swift" {
    let relative = DocsManifest.relativePath(url.path)
    // Code only: string literals (fixtures) and comments must not declare classes.
    let text = LintSource(url: url).code.joined(separator: "\n")
    files.append(DocsSwiftFile(path: relative, text: text, inSupport: relative.hasPrefix("Support/")))
  }
  return files
}

/// Every class name in the groups: the arrays under `groups` and the top-level arrays such as `offline`.
private func groupedClassNames(in data: Data) throws -> [String] {
  guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
    return []
  }
  var names: [String] = []
  for value in object.values {
    if let list = value as? [String] {
      names += list
    } else if let groups = value as? [String: [String]] {
      for list in groups.values {
        names += list
      }
    }
  }
  return names
}

/// The `skippedTests` of every test target in an xctestplan.
private func skippedTests(in data: Data) throws -> Set<String> {
  guard
    let plan = try JSONSerialization.jsonObject(with: data) as? [String: Any],
    let targets = plan["testTargets"] as? [[String: Any]]
  else {
    return []
  }
  return Set(targets.flatMap { ($0["skippedTests"] as? [String]) ?? [] })
}

/// The outcome of ``portedFailures(goldens:repoint:repoRoot:strict:)``.
private struct PortedResult {
  let failures: [String]
  let notPorted: Int
  let checked: Int
}

/// Checks each golden id against the files that `repoint.json` lists for its old path.
private func portedFailures(
  goldens: [String: [String: String]],
  repoint: [String: [String]],
  changes: [ApprovedTextChange],
  repoRoot: URL,
  strict: Bool
) throws -> PortedResult {
  var failures: [String] = []
  var notPorted = 0
  var checked = 0
  for oldPath in goldens.keys.sorted() {
    for (id, storedGolden) in (goldens[oldPath] ?? [:]).sorted(by: { $0.key < $1.key }) {
      let matches = try extractions(id: id, targets: repoint[oldPath] ?? [], repoRoot: repoRoot)
      guard !matches.isEmpty else {
        notPorted += 1
        if strict {
          failures.append("\(oldPath) snippet.\(id) is not found in any listed file (strict mode)")
        }
        continue
      }
      guard matches.count == 1 else {
        failures.append("\(oldPath) snippet.\(id) is found in \(matches.map(\.file)); it must be in exactly one")
        continue
      }
      checked += 1
      let golden: String
      do {
        golden = try applyApprovedChanges(changes, path: oldPath, id: id, to: storedGolden)
      } catch {
        failures.append("\(error)")
        continue
      }
      let actual = matches[0].text
      if !actual.utf8.elementsEqual(golden.utf8) {
        let diff = unifiedDifference(golden: golden, actual: actual)
        print("\(matches[0].file) snippet.\(id) differs from \(oldPath):\n\(diff)")
        failures.append("\(matches[0].file) snippet.\(id) differs from \(oldPath):\n\(diff)")
      }
    }
  }
  return PortedResult(failures: failures, notPorted: notPorted, checked: checked)
}

/// Applies the approved changes for one golden to its text. Each `from` must occur exactly once in the golden.
private func applyApprovedChanges(
  _ changes: [ApprovedTextChange],
  path: String,
  id: String,
  to golden: String
) throws -> String {
  var text = golden
  for change in changes where change.path == path && change.id == id {
    let occurrences = text.components(separatedBy: change.from).count - 1
    guard occurrences == 1 else {
      throw ApprovedChangeError(
        message: "approved change for \(path) snippet.\(id) (approved \(change.date) by \(change.approvedBy)): "
          + "the from text \"\(change.from)\" occurs \(occurrences) times in the golden, expected exactly once"
      )
    }
    text = text.replacingOccurrences(of: change.from, with: change.to)
  }
  return text
}

/// A failure to apply an approved change. Its description is the message.
private struct ApprovedChangeError: Error, CustomStringConvertible {
  let message: String

  var description: String { message }
}

/// The listed files in which the docs extractor finds `id`, with the extracted text.
private func extractions(id: String, targets: [String], repoRoot: URL) throws -> [(file: String, text: String)] {
  var matches: [(file: String, text: String)] = []
  for target in targets {
    let content = try String(contentsOf: repoRoot.appendingPathComponent(target), encoding: .utf8)
    if let text = SnippetExtractor.docsExtract(content, id: id) {
      matches.append((file: target, text: text))
    }
  }
  return matches
}

/// Every region in a listed file needs a golden from an old path that points at that file, or an approval.
private func unexplainedRegionFailures(
  goldens: [String: [String: String]],
  repoint: [String: [String]],
  approvals: NewSnippetApprovals,
  repoRoot: URL
) -> [String] {
  var failures: [String] = []
  for target in Set(repoint.values.flatMap { $0 }).sorted() {
    let (regions, _) = SnippetScan.scan(fileURL: repoRoot.appendingPathComponent(target))
    for region in regions {
      let hasGolden = repoint.contains { entry in
        entry.value.contains(target) && goldens[entry.key]?[region.id] != nil
      }
      let approved = approvals.approved.contains { $0.file == target && $0.id == region.id }
      if !hasGolden, !approved {
        failures.append(
          "\(target):\(region.startLine) snippet.\(region.id) has no golden for an old path that points at this file, "
            + "and is not approved in new-snippets.json"
        )
      }
    }
  }
  return failures
}

/// A snippet defect fixture written to a temporary directory.
private struct SnippetDefect {
  let name: String
  let line: Int
  let fragment: String
  let text: String
}

/// The decoded `extractor-fixtures.json`, a file generated from `src/helper/codeSnippetFetcher.ts`.
private struct ExtractorFixtures: Decodable {
  let source: String
  let cases: [ExtractorFixture]
}

private struct ExtractorFixture: Decodable {
  let name: String
  let text: String
  let ids: [String]
  let prefixes: [String]
  let expected: [String]
}

/// The decoded `Offline/Fixtures/new-snippets.json`: new sample text that the user has approved.
private struct NewSnippetApprovals: Decodable {
  let approved: [NewSnippetApproval]
}

private struct NewSnippetApproval: Decodable {
  let file: String
  let id: String
  let approvedOn: String
}

/// The decoded `Offline/Fixtures/approved-changes.json`: text changes the user approved for the published samples.
private struct ApprovedTextChanges: Decodable {
  let changes: [ApprovedTextChange]
}

/// One approved change: in the golden of `path` and `id`, `from` becomes `to`. Nothing else may differ.
private struct ApprovedTextChange: Decodable {
  let path: String
  let id: String
  let from: String
  let to: String
  let date: String
  let approvedBy: String
}

/// A short unified-style diff at the first line that differs. Tabs show as `\t`, trailing spaces as `·`.
private func unifiedDifference(golden: String, actual: String) -> String {
  let goldenLines = golden.components(separatedBy: "\n")
  let actualLines = actual.components(separatedBy: "\n")
  let lineCount = max(goldenLines.count, actualLines.count)
  let index = (0..<lineCount).first { position in
    position >= goldenLines.count || position >= actualLines.count
      || !goldenLines[position].utf8.elementsEqual(actualLines[position].utf8)
  } ?? 0
  let goldenLine = index < goldenLines.count ? visibleWhitespace(goldenLines[index]) : "<no line>"
  let actualLine = index < actualLines.count ? visibleWhitespace(actualLines[index]) : "<no line>"
  return "--- golden\n+++ extracted\n@@ line \(index + 1) @@\n-\(goldenLine)\n+\(actualLine)"
}

private func visibleWhitespace(_ line: String) -> String {
  let trailingSpaces = line.reversed().prefix { $0 == " " }.count
  let body = String(line.dropLast(trailingSpaces)).replacingOccurrences(of: "\t", with: "\\t")
  return body + String(repeating: "·", count: trailingSpaces)
}

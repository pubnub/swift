//
//  DocsSnippetDocsCheckTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import XCTest

/// The docs side of the tier. Needs a docs checkout (`DOCS_REPO`), so it is not in the offline group.
final class DocsSnippetDocsCheckTests: XCTestCase {
  /// Every Swift embed in the docs must map to a covered tier region. The table is printed on every run.
  /// An old `Snippets/` path is resolved through `repoint.json`. A NOT COVERED or ambiguous embed, or a non-master ref,
  /// fails the test only when `DOCS_CHECK_STRICT=1`.
  func test_DocsCheck_EveryEmbed_IsCovered() throws {
    // Arrange
    let environment = ProcessInfo.processInfo.environment
    guard let docsPath = environment["DOCS_REPO"], !docsPath.isEmpty else {
      XCTFail("DOCS_REPO is not set: run the docs_snippets_docs_check lane or set TEST_RUNNER_DOCS_REPO")
      return
    }
    let docsRoot = URL(fileURLWithPath: docsPath, isDirectory: true)
    let strict = environment["DOCS_CHECK_STRICT"] == "1"
    guard FileManager.default.fileExists(atPath: docsRoot.path) else {
      XCTFail("docs repo not found at \(docsRoot.path); set DOCS_REPO to a docs checkout")
      return
    }
    let coverage = try DocsManifest.loadCoverage()
    let repoint = try DocsCheck.loadRepoint()

    // Act
    let report = try DocsCheck.run(docsRoot: docsRoot, coverage: coverage, repoint: repoint)

    // Assert
    print(report.summary)
    if strict {
      XCTAssertTrue(
        report.notCovered.isEmpty,
        "\(report.notCovered.count) docs embeds are NOT COVERED: "
          + report.notCovered.keys.map(\.label).sorted().joined(separator: ", ")
      )
      XCTAssertTrue(
        report.ambiguous.isEmpty,
        "\(report.ambiguous.count) docs embeds are ambiguous: "
          + report.ambiguous.keys.map(\.label).sorted().joined(separator: ", ")
      )
      XCTAssertTrue(report.wrongRefs.isEmpty, "\(report.wrongRefs.count) docs embeds do not point at refs/heads/master")
    }
  }
}

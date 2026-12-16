//
//  QuickstartFixturesDocsSnippetTests.swift
//
//  Copyright (c) PubNub Inc.
//  All rights reserved.
//
//  This source code is licensed under the license found in the
//  LICENSE file in the root directory of this source tree.
//

import Foundation
import XCTest

/// Offline checks for the quickstart fixtures in `Quickstart/Fixtures/`. No keys, no network.
///
/// The fixtures are `.txt` files so that they are not compiled, linted as Swift, or built by SwiftPM. Each test reads the
/// text, extracts the region, and compares it with the live-tested parts or with the SDK.
final class QuickstartFixturesDocsSnippetTests: XCTestCase {
  func test_QuickstartComplete_LiveTestedParts_EqualsCompleteSample() throws {
    // Arrange
    let root = try repositoryRoot()
    let fixtures = root.appendingPathComponent("Tests/PubNubIntegrationTests/DocsSnippets/Quickstart")
    let complete = try extractedRegion(
      id: "quickstart-complete",
      in: fixtures.appendingPathComponent("Fixtures/quickstart-main.swift.txt")
    )
    let initialize = try extractedRegion(
      id: "quickstart-initialize",
      in: fixtures.appendingPathComponent("QuickstartDocsSnippetDeclarations.swift")
    )
    let testsFile = fixtures.appendingPathComponent("QuickstartDocsSnippetTests.swift")
    let subscribe = try extractedRegion(id: "quickstart-subscribe", in: testsFile)
    let publish = try extractedRegion(id: "quickstart-publish", in: testsFile)
    let run = try extractedRegion(id: "quickstart-run", in: testsFile)

    // Act
    let joined = [initialize, subscribe, publish, run].joined(separator: "\n\n")

    // Assert
    XCTAssertEqual(complete, joined)
  }

  func test_SetUpPackageManifest_FromVersion_EqualsSDKVersion() throws {
    // Arrange
    let root = try repositoryRoot()
    let quickstart = root.appendingPathComponent("Tests/PubNubIntegrationTests/DocsSnippets/Quickstart")
    let manifest = try extractedRegion(
      id: "set-up-package-manifest",
      in: quickstart.appendingPathComponent("Fixtures/quickstart-package.swift.txt")
    )
    let constants = try String(
      contentsOf: root.appendingPathComponent("Sources/PubNub/Helpers/Constants.swift"),
      encoding: .utf8
    )

    // Act
    let fromVersion = try XCTUnwrap(quotedValue(after: "from: \"", in: manifest))
    let sdkVersion = try XCTUnwrap(quotedValue(after: "pubnubSwiftSDKVersion: String = \"", in: constants))

    // Assert
    XCTAssertEqual(fromVersion, sdkVersion)
  }

  /// The repository root, five folders above this file.
  private func repositoryRoot() throws -> URL {
    URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent()
  }

  /// The text of region `id` in `file`, extracted the way the docs extractor does. Fails the test when it is missing.
  private func extractedRegion(id: String, in file: URL) throws -> String {
    let content = try String(contentsOf: file, encoding: .utf8)
    return try XCTUnwrap(SnippetExtractor.docsExtract(content, id: id), "no region \(id) in \(file.lastPathComponent)")
  }

  /// The text between `prefix` and the next double quote, or `nil` when `prefix` is not in `text`.
  private func quotedValue(after prefix: String, in text: String) -> String? {
    guard let rest = text.components(separatedBy: prefix).dropFirst().first else {
      return nil
    }
    return String(rest.prefix { $0 != "\"" })
  }
}

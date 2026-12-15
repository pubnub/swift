# AGENTS.md

This file provides guidance to AI coding tools working in this repository.

## Scope

This repository contains the official PubNub Swift SDK. The main supported public SDK surface is `PubNubSDK` (the Core SDK). The optional `PubNubServerSDK` (the Server SDK) depends on it.

Prefer guidance in this file over assumptions from source layout alone. If repository structure and this file disagree, update this file as part of the change.

## Public Surface

- The primary public entry point is `PubNub` in `Sources/PubNub/PubNub.swift`.
- Client configuration is provided through `PubNubConfiguration`.
- The Swift Package Manager product imported by clients is `PubNubSDK`.
- The Server SDK's sources are in `Sources/PubNubServer/`, and its Swift Package Manager product is `PubNubServerSDK`. It ships through SPM and Carthage only; the podspec builds the Core SDK alone.
- Core SDK declarations the Server SDK needs use `package` access, so they stay out of the public API. Every build of the Core SDK needs a Swift package name: SPM sets one itself, the `PubNubSDK` and `PubNubServerSDK` Xcode targets set `SWIFT_PACKAGE_NAME = PubNubSDK`, and the podspec sets it in `pod_target_xcconfig`. A new framework target that uses `package` declarations needs the same setting.

## Coding Standards

Read and follow `CODING_STANDARDS.md` before writing or changing production Swift library code. It is the only place for production code quality and style rules. This file does not restate them.

## Dependencies

- The SDK has zero external production dependencies. Do not add any.
- Distribution is supported via SPM (primary) and Carthage. New releases are no longer published to CocoaPods Trunk (read-only since December 2, 2026), but `PubNubSwift.podspec` stays so existing CocoaPods projects can install from Git by tag.
- The only test dependency is Cucumberish (CocoaPods, for contract tests).

## Testing

To write, change, or review a unit or integration test, use the `swift-test-writer` skill (`.agents/skills/swift-test-writer/SKILL.md`). It is the only place for test code rules and the test-writing procedure.

### Unit Tests (`Tests/PubNubUnitTests/`)

- SwiftPM test target `PubNubTests`; also part of `PubNub.xcodeproj`, which is what CI runs.
- Helpers in `Tests/PubNubUnitTests/Support/`.

### Server SDK Unit Tests (`Tests/PubNubServerUnitTests/`)

- SwiftPM test target `PubNubServerTests`; also an Xcode target of the same name, run by the `PubNub` scheme.

### Integration Tests (`Tests/PubNubIntegrationTests/`)

- Require real PubNub API keys and make actual network requests. Run through Xcode / Fastlane only (not `swift test`).
- Helpers in `Tests/PubNubIntegrationTests/Support/`.
- The docs snippet classes are skipped in `PubNubIntegration.xctestplan` and run from their own test plan (see Docs Snippet Tests).

### Docs Snippet Tests (`Tests/PubNubIntegrationTests/DocsSnippets/`)

- Live tests for every code sample the public Swift SDK docs embed. See Documentation Snippets for the rules.
- Part of the `PubNubIntegration` target, run through the `PubNubDocsSnippets.xctestplan` test plan and the `docs_snippets_*` Fastlane lanes only.
- One folder per area, plus `Support/` (clients, resource names, waits), `Maintenance/` (janitor, preflight) and `Offline/` (extractor, marker lint, `coverage.json` manifest, docs check). The offline checks need no keys and no network.
- `groups.json` lists the test classes of each API group. A new class also goes into `skippedTests` of `PubNubIntegration.xctestplan`. After adding, moving or removing a region, regenerate `coverage.json` with `TEST_RUNNER_LIVE_MANIFEST_WRITE=1 bundle exec fastlane docs_snippets_offline`.
- Keys come from the `PUBLISH_KEY`, `SUBSCRIBE_KEY`, `PAM_*` and `DS_*` environment variables, or from the file named by `LIVE_ENV_FILE`. Never print or commit them.
- CI: `.github/workflows/live-integration.yml` runs the offline checks, then one job per group, on non-draft pull requests into master and on demand. `.github/workflows/cancel-superseded-live-runs.yml` cancels older live runs of the same pull request.

### Contract Tests (`Tests/PubNubContractTests/`)

- CI-managed BDD tests using Cucumberish; do not modify without coordination.

### Validation

Use the smallest relevant validation step first. For unit tests that is `swift test`; use `xcodebuild` when test files were added, moved, or renamed, when the Xcode project changed, or for platform-specific changes. `MACOSX_DEPLOYMENT_TARGET=12.0` is required because the project's own 10.15 target is rejected by current Xcode. If the project target is raised, drop the override here.

```bash
swift build
swift test --filter <TestClassName>
xcodebuild build -project PubNub.xcodeproj -scheme PubNubServerSDK -destination 'platform=macOS' MACOSX_DEPLOYMENT_TARGET=12.0
xcodebuild test -project PubNub.xcodeproj -scheme PubNub -destination 'platform=macOS' -only-testing:PubNubTests/<TestClassName> MACOSX_DEPLOYMENT_TARGET=12.0
swiftlint
```

For Server SDK tests, use `-only-testing:PubNubServerTests/<TestClassName>` with the `PubNub` scheme.

`test_Constant_PubnubSwiftSDKVersion_MatchesBundleVersion` is skipped under `swift test`; only Xcode builds carry the bundle version.

For docs snippet changes, run the offline lane first (no keys, no network), then the live lane for the changed classes:

```bash
bundle exec fastlane docs_snippets_offline
bundle exec fastlane docs_snippets_test only_testing:<Class[/method],...>
bundle exec fastlane docs_snippets_test group:<group from groups.json, or all>
bundle exec fastlane docs_snippets_docs_check docs_repo:<path to a docs checkout>
```

`docs_snippets_test` runs the janitor before and after the tests (`LIVE_JANITOR=off` skips it). `docs_snippets_janitor` and `docs_snippets_preflight` run the janitor and the keyset checks alone. Local live runs share the keysets with CI, so do not run them while a CI live run is in progress. Live runs on one machine wait for each other through a lock file (`LIVE_LOCK_TIMEOUT_MIN`, default 45). The docs check prints its report; `DOCS_CHECK_STRICT=1` makes it fail on any embed it cannot match to a region.

Additional CI and Xcode-based validation is defined in `fastlane/Fastfile`.

## Documentation Comments

To write, change, or review DocC comments on public API, use the `swift-docc-author` skill (`.agents/skills/swift-docc-author/SKILL.md`). It is the only place for DocC comment rules.

## Documentation Snippets

The code samples that the docs embed live in the docs snippet tests, `Tests/PubNubIntegrationTests/DocsSnippets/{Area}/`. Each sample is a region of a live test, and the docs extract the region text from the file on `master`.

- Use only public `PubNubSDK` and `PubNubServerSDK` APIs: released ones, or ones added in the same change. Follow the closest sample in the same area.
- A region starts with `// snippet.<id>` and ends with `// snippet.end`. It sits in a `test_` method and is followed by assertions, or it sits at file scope in a `*Declarations.swift` file with a `// lint: used-by <test>` line. The only file-scope region allowed in a `*Tests.swift` file is the compile-only `import` region at the top, so the docs can embed `import`, `pubnub` and the sample from one file. `Offline/LintMarkers.swift` holds the full rule list.
- Preserve region boundaries and existing ids: the docs embed them by id. Use `// snippet.hide` / `// snippet.show` for scaffolding that must not appear in the extracted text.
- A region's text is what readers copy from the docs. Change it only on purpose, and check the docs page that embeds it.
- Add a sample for new public API as a live test in the matching area.
- Moving a region to another file changes its embed url: tell the docs team, because the docs pages point at the file path.

## Migration Guides

To draft or review a major-version migration guide, use the `swift-migration-guide-writer` skill (`.agents/skills/swift-migration-guide-writer/SKILL.md`). It is the only place for migration guide scope, evidence, and writing rules.

## Pull Requests

To write a PR title or PR description, or to open or edit a PR, use the `swift-pr-writer` skill (`.agents/skills/swift-pr-writer/SKILL.md`). It is the only place for PR text rules. Pull requests are squash-merged, so branch commit messages are free-form.

## Editing Rules

- Preserve existing PubNub copyright headers.
- Swift files must pass `swiftlint --fix` followed by `swiftlint --strict` before a change is complete.
- Prefer updating tests when changing public behavior.
- Do not expose unreleased, internal, or not-yet-announced features in documentation, snippets, comments intended for users, or user-facing output.
- If you change repository structure, test targets, or validation commands, update this file in the same change.

## Tooling

Hooks in `.claude/hooks/` (registered in `.claude/settings.json`) are silent on success; they write to stderr and exit 2 only when Claude must act, and never block on their own failures.

- `run-swiftlint.sh`: after every Swift edit, runs `swiftlint --fix` then `--strict`. The edit is already applied; fix remaining violations and re-read the file after a reformat.
- `check-test-registered.sh`: after a unit or integration test edit, reports if the file is missing from `project.pbxproj`.
- `run-swift-build.sh` (`Stop`): runs `swift build --build-tests` when `Sources/` changed and reports errors only. Passing does not guarantee the Xcode build compiles.

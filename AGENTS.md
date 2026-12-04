# AGENTS.md

This file provides guidance to AI coding tools working in this repository.

## Scope

This repository contains the official PubNub Swift SDK. The main supported public SDK surface is `PubNubSDK`.

`PubNubUser/`, `PubNubSpace/`, and `PubNubMembership/` are legacy modules that are no longer advertised and are not part of `PubNubSDK`. Do not change them unless the task is about them.

Prefer guidance in this file over assumptions from source layout alone. If repository structure and this file disagree, update this file as part of the change.

## Public Surface

- The primary public entry point is `PubNub` in `Sources/PubNub/PubNub.swift`.
- Client configuration is provided through `PubNubConfiguration`.
- The Swift Package Manager product imported by clients is `PubNubSDK`.

## Coding Standards

Read and follow `CODING_STANDARDS.md` before writing or changing production Swift library code. It is the only place for production code quality and style rules. This file does not restate them.

## Dependencies

- The SDK has zero external production dependencies. Do not add any.
- Distribution is supported via SPM (primary), CocoaPods, and Carthage.
- The only test dependency is Cucumberish (CocoaPods, for contract tests).

## Testing

To write, change, or review a unit or integration test, use the `swift-test-writer` skill (`.agents/skills/swift-test-writer/SKILL.md`). It is the only place for test code rules and the test-writing procedure.

### Unit Tests (`Tests/PubNubUnitTests/`)

- SwiftPM test target `PubNubTests`; run with `swift test --filter <TestClassName>`.
- CI runs them from `PubNub.xcodeproj` (`PubNub` scheme). Run them there too after adding, moving, or renaming test files, or changing platform-specific code:

  ```bash
  xcodebuild test -project PubNub.xcodeproj -scheme PubNub -destination 'platform=macOS' -only-testing:PubNubTests/<TestClassName> MACOSX_DEPLOYMENT_TARGET=12.0
  ```

  `MACOSX_DEPLOYMENT_TARGET=12.0` is required because current Xcode rejects the project's own 10.15 target. If the project target is raised, drop the override here.
- `test_Constant_PubnubSwiftSDKVersion_MatchesBundleVersion` is skipped under `swift test`; only Xcode builds carry the bundle version.
- Further CI and Xcode-based validation is defined in `fastlane/Fastfile`.
- Helpers in `Tests/PubNubUnitTests/Support/`.

### Integration Tests (`Tests/PubNubIntegrationTests/`)

- Make real network requests; Xcode only (`PubNubIntegration` scheme), not `swift test`.
- Keys come from `PubNub.xcodeproj/PubNubTests_Info.plist`; `bundle exec fastlane integration_tests` writes them there from `SDK_PUB_KEY` and `SDK_SUB_KEY`.
- DataSync keys come from `PubNub.xcodeproj/PubNubDataSyncTests_Info.plist`; the same lane writes them there from `SDK_DS_PUB_KEY`, `SDK_DS_SUB_KEY`, and `SDK_DS_SECRET_KEY`.
- Never commit real keys.
- The DataSync healthcare suites need the classes created by `Scripts/DataSync/create-classes.sh` on the keyset.
- Helpers in `Tests/PubNubIntegrationTests/Support/`.

### Contract Tests (`Tests/PubNubContractTests/`)

- Run the shared cross-SDK spec with Cucumberish against a mock server, in CI only.
- `Features/` is downloaded from that spec at CI time and is not committed; never edit it.
- `Steps/` and `Support/` are SDK code: update them when an API change breaks them, but never change what a step asserts to make a scenario pass. A failing scenario means the SDK or the spec is wrong, so raise it with the user.

## Documentation Comments

To write, change, or review DocC comments on public API, use the `swift-docc-author` skill (`.agents/skills/swift-docc-author/SKILL.md`). It is the only place for DocC comment rules.

## Documentation Snippets

Snippets in `Snippets/{Area}/` are compiled, consumer-facing examples used by documentation tooling.

- Use only released public `PubNubSDK` APIs and follow the closest snippet in the same area.
- Keep each file compilable. Use wrapper functions when examples need declaration isolation or availability checks.
- Preserve `// snippet.<id>` / `// snippet.end` boundaries and existing IDs.
- Use `// snippet.hide` / `// snippet.show` for compilation scaffolding that should not appear in extracted output.
- Add snippets for new public API and validate snippet changes with `swift build`.

## Migration Guides

To draft or review a major-version migration guide, use the `swift-migration-guide-writer` skill (`.agents/skills/swift-migration-guide-writer/SKILL.md`). It is the only place for migration guide scope, evidence, and writing rules.

## Pull Requests

To write a PR title or PR description, or to open or edit a PR, use the `swift-pr-writer` skill (`.agents/skills/swift-pr-writer/SKILL.md`). It is the only place for PR text rules. Pull requests are squash-merged, so branch commit messages are free-form.

## Editing Rules

- Preserve existing PubNub copyright headers.
- Changes to Swift sources, tests, or fixtures must pass `Scripts/check-swift-changes.sh`: SwiftLint (`--fix`, then `--strict`; `--no-fix` skips the rewrite) and a check that each file is in the right build phase and target of `PubNub.xcodeproj`, which CI misses (a missing test never runs).
- Run `Scripts/check-swift-changes.sh` yourself unless a hook does (see Tooling).
- Do not change the version fields listed in `.github/workflows/release/versions.json`; the release bot sets them.
- Prefer updating tests when changing public behavior.
- Do not expose unreleased, internal, or not-yet-announced features in documentation, snippets, comments intended for users, or user-facing output.
- If you change repository structure, test targets, or how tests are run, update this file in the same change.

## Tooling

Claude Code runs the checks above automatically through hooks in `.claude/hooks/` (registered in `.claude/settings.json`). Other tools do not run these hooks, so run the commands yourself. The hooks are silent on success; they write to stderr and exit 2 only when Claude must act, and never block on their own failures.

- `check-hook-tools.sh` (`SessionStart`): warns when `jq`, `swiftlint`, or `python3` is missing, since the other hooks skip their checks without them.
- `mark-turn-start.sh` (`UserPromptSubmit`): records when each turn starts, so the `Stop` hooks consider only files changed during the turn and not the user's earlier uncommitted work. Files the user edits by hand while a turn runs still count.
- `check-swift-changes.sh`: runs the script with `--fix` on the edited file after each Edit or Write. At `Stop`, runs it with `--no-fix` on the files changed during the turn, to catch shell edits without rewriting anything. Fix what it reports and re-read files SwiftLint reformatted.
- `guard-protected-files.py` (`PreToolUse`): blocks Edit and Write on `Tests/PubNubContractTests/Features/` and edits that change or remove a release-bot version field. Shell edits are not covered.
- `run-swift-build.sh` (`Stop`): runs `swift build --build-tests` when Swift files in `Sources/`, `Snippets/`, or `Tests/PubNubUnitTests/` changed during the turn, and reports errors only. Passing does not guarantee the Xcode build compiles.

The force-push deny rules in `.claude/settings.json` are a speed bump, not a guarantee: they match common spellings only.

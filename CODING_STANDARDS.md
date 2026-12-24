# Coding Standards

This document is the source of truth for production Swift library code quality and style in this repository. Rules for test code live in the `swift-test-writer` skill (`.agents/skills/swift-test-writer/SKILL.md`). Repository layout, workflow, and validation commands live in `AGENTS.md`.

## Production Swift Library Code

Apply these rules to production Swift library code. They set the target for new and changed code; existing code is migrated gradually. Do not rewrite existing code to conform unless the task is about it, and never change the behavior of a public API to satisfy a rule.

- Use `struct` or `enum` unless the type needs identity, inheritance, or Objective-C interoperability. State the reason in a comment on any new `class`.
- Default to `internal`. Use `private` for helpers used by a single type or file. Use `public` only for API that SDK consumers call or implement. Do not widen the access level of an existing declaration without noting it in the PR description.
- Do not introduce force unwraps (`!`), `try!`, `as!`, implicitly unwrapped optionals, `fatalError`, or `preconditionFailure`.
- Do not introduce a new protocol or generic parameter unless at least two production types conform to it or use it, or a test double requires it.
- Do not introduce `try?` or an empty `catch` that discards an error the caller or user would need to know about. When converting an error into another type, keep the original as the underlying or associated error.
- Split long or complex code to fit the limits in `.swiftlint.yml` instead of disabling a rule.
- Protect shared mutable state with `Atomic<T>` or a serial `DispatchQueue`; use another lock only for needs they can't meet, such as reentrancy. Never block a thread waiting for asynchronous work.
- Do not introduce `async`/`await`, actors or `Task` in production code; the SDK is callback-based until the concurrency migration.
- Report failures as `PubNubError` with an existing reason. Add a new reason only when none fits.
- Log through `logger` with a `LogCategory`, never `print` or `NSLog` outside the log writers. Redact keys, tokens and auth values with `redacted()` or `fullyRedacted`.
- `APIs/` methods take `custom requestConfig` with a default value, pass it to `route(custom:)` and its `customConfiguration` to the router, and leave validation, request building and decoding to the Router and ResponseDecoder.
- Use only language features available in Swift 5.9. CI compiles with a newer Xcode and does not catch newer ones.

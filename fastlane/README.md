fastlane documentation
----

# Installation

Make sure you have the latest version of the Xcode command line tools installed:

```sh
xcode-select --install
```

For _fastlane_ installation instructions, see [Installing _fastlane_](https://docs.fastlane.tools/#installing-fastlane)

# Available Actions

### test

```sh
[bundle exec] fastlane test
```

Executes SDK Unit Tests

### contract_test

```sh
[bundle exec] fastlane contract_test
```

Executes Acceptance Tests

### integration_test

```sh
[bundle exec] fastlane integration_test
```

Executes Integration Tests

### docs_snippets_offline

```sh
[bundle exec] fastlane docs_snippets_offline
```

Runs the offline docs snippet checks (no keys, no network)

### docs_snippets_docs_check

```sh
[bundle exec] fastlane docs_snippets_docs_check
```

Checks the docs embeds against the docs snippet tests (no keys, no network). Options: docs_repo:<path> (default ENV['DOCS_REPO'])

### docs_snippets_test

```sh
[bundle exec] fastlane docs_snippets_test
```

Runs docs snippet tests live. Options: group:<name or all>, or only_testing:<Class[/method],...> (overrides group). LIVE_JANITOR=off skips the janitor

### docs_snippets_janitor

```sh
[bundle exec] fastlane docs_snippets_janitor
```

Runs the docs snippet janitor class live (removes the live test resources)

### docs_snippets_preflight

```sh
[bundle exec] fastlane docs_snippets_preflight
```

Runs the docs snippet preflight class live (checks the keysets before a run)

### lint_cocoapods

```sh
[bundle exec] fastlane lint_cocoapods
```

Lints a release using Cocoapods

### lint_swift_package_manager

```sh
[bundle exec] fastlane lint_swift_package_manager
```

Lints a release using Swift Package Manager

### build_example

```sh
[bundle exec] fastlane build_example
```

Builds SDK example applications

----

This README.md is auto-generated and will be re-generated every time [_fastlane_](https://fastlane.tools) is run.

More information about _fastlane_ can be found on [fastlane.tools](https://fastlane.tools).

The documentation of _fastlane_ can be found on [docs.fastlane.tools](https://docs.fastlane.tools).

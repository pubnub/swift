#!/bin/bash
#
# check-swift-changes.sh: the local checks every change to Swift sources, tests, or test fixtures must pass.
#
# Usage:
#   Scripts/check-swift-changes.sh            # checks every file changed against HEAD, plus untracked files
#   Scripts/check-swift-changes.sh FILE...    # checks only the given files
#
# For each file:
#   - Swift files: `swiftlint --fix`, then `swiftlint lint --strict`; remaining violations are reported.
#   - Files that Xcode compiles or bundles: reports any that are missing from PubNub.xcodeproj.
#
# Exit status: 0 when every check passes, 1 when something needs fixing (details on stdout).
# A missing swiftlint is reported on stderr and does not fail the run.

ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || {
  echo "Not inside a git repository." >&2
  exit 0
}
cd "$ROOT" || exit 0

PBXPROJ="PubNub.xcodeproj/project.pbxproj"

if [[ $# -gt 0 ]]; then
  FILES=$(printf '%s\n' "$@" | sed "s|^$ROOT/||")
else
  FILES=$( {
    git diff --name-only --diff-filter=d HEAD
    git ls-files --others --exclude-standard
  } 2>/dev/null | sort -u)
fi

SWIFT_FILES=()
PROBLEMS=""

while IFS= read -r file; do
  [[ -n "$file" && -f "$file" ]] || continue
  [[ "$file" == *.swift ]] && SWIFT_FILES+=("$file")

  # The build phase each file must belong to; contract tests are excluded from SwiftLint and not covered
  case "$file" in
    Sources/PubNub/*.swift) phase="Sources"; target="PubNub" ;;
    Tests/PubNubUnitTests/Support/Responses/*.json) phase="Resources"; target="PubNubTests" ;;
    Tests/PubNubUnitTests/*.swift) phase="Sources"; target="PubNubTests" ;;
    Tests/PubNubIntegrationTests/*.swift) phase="Sources"; target="PubNubIntegration" ;;
    *) continue ;;
  esac

  # Matching on the file name cannot confirm the target, but it catches the common "forgot to add it" case
  if [[ -r "$PBXPROJ" ]] && ! grep -qF -- "/* $(basename "$file") in $phase */" "$PBXPROJ"; then
    PROBLEMS+="$file is not in $PBXPROJ; add it to the $phase build phase of the $target target."$'\n'
  fi
done <<<"$FILES"

if [[ ${#SWIFT_FILES[@]} -gt 0 ]]; then
  if command -v swiftlint >/dev/null 2>&1; then
    # Without --force-exclude, SwiftLint would lint a file passed by name even if .swiftlint.yml excludes it
    LINT_ARGS=(--quiet --force-exclude)

    swiftlint --fix "${LINT_ARGS[@]}" "${SWIFT_FILES[@]}" >/dev/null 2>&1

    if ! LINT_OUTPUT=$(swiftlint lint --strict "${LINT_ARGS[@]}" "${SWIFT_FILES[@]}" 2>&1) && [[ -n "$LINT_OUTPUT" ]]; then
      PROBLEMS+="SwiftLint violations remain:"$'\n'"$(sed "s|^$ROOT/||" <<<"$LINT_OUTPUT")"$'\n'
    fi
  else
    echo "swiftlint not found; skipping lint." >&2
  fi
fi

[[ -z "$PROBLEMS" ]] && exit 0

printf '%s' "$PROBLEMS"
exit 1

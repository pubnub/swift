#!/bin/bash
#
# check-swift-changes.sh: the local checks every change to Swift sources, tests, or test fixtures must pass.
#
# Usage:
#   Scripts/check-swift-changes.sh [--no-fix]            # checks every file changed against HEAD, plus untracked files
#   Scripts/check-swift-changes.sh [--no-fix] FILE...    # checks only the given files (paths relative to the current directory)
#
# For each file:
#   - Swift files: `swiftlint --fix`, then `swiftlint lint --strict`; remaining violations are reported.
#     With --no-fix, only `swiftlint lint --strict` runs and no file is changed.
#   - Files that Xcode compiles or bundles: reports any that are missing from their build phase and target in
#     PubNub.xcodeproj (see Scripts/xcodeproj-missing-files.py).
#
# Exit status: 0 when every check passes, 1 when something needs fixing (details on stdout).
# A missing swiftlint, python3, or plutil is reported on stderr and skips that check without failing the run.

FIX=true
if [[ "$1" == "--no-fix" ]]; then
  FIX=false
  shift
fi

ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || {
  echo "Not inside a git repository." >&2
  exit 0
}

# Resolve the given paths before leaving the current directory, so relative paths keep working from a subdirectory
FILES=""
for arg in "$@"; do
  [[ "$arg" == /* ]] || arg="$PWD/$arg"
  if ! dir=$(cd "$(dirname "$arg")" 2>/dev/null && pwd -P) || [[ ! -f "$arg" ]]; then
    echo "$arg: no such file; skipped." >&2
    continue
  fi
  if [[ "$dir/" != "$ROOT/"* ]]; then
    echo "$arg: outside $ROOT; skipped." >&2
    continue
  fi
  FILES+="${dir#"$ROOT"}/$(basename "$arg")"$'\n'
done
FILES=$(sed 's|^/||' <<<"$FILES")

cd "$ROOT" || exit 0

PBXPROJ="PubNub.xcodeproj/project.pbxproj"

if [[ $# -eq 0 ]]; then
  FILES=$( {
    git diff --name-only --diff-filter=d HEAD
    git ls-files --others --exclude-standard
  } 2>/dev/null | sort -u)
fi

SWIFT_FILES=()
EXPECTED=""
PROBLEMS=""

while IFS= read -r file; do
  [[ -n "$file" && -f "$file" ]] || continue
  [[ "$file" == *.swift ]] && SWIFT_FILES+=("$file")

  # The build phase and target each file must belong to; contract tests are excluded from SwiftLint and not covered
  case "$file" in
    Sources/PubNub/*.swift) EXPECTED+="$file"$'\tSources\tPubNubSDK\n' ;;
    Tests/PubNubUnitTests/Support/Responses/*.json) EXPECTED+="$file"$'\tResources\tPubNubTests\n' ;;
    Tests/PubNubUnitTests/*.swift) EXPECTED+="$file"$'\tSources\tPubNubTests\n' ;;
    Tests/PubNubIntegrationTests/*.swift) EXPECTED+="$file"$'\tSources\tPubNubIntegration\n' ;;
  esac
done <<<"$FILES"

if [[ -n "$EXPECTED" && -r "$PBXPROJ" ]]; then
  if ! command -v python3 >/dev/null 2>&1; then
    echo "python3 not found; skipping the $PBXPROJ check." >&2
  elif MISSING=$(python3 -I Scripts/xcodeproj-missing-files.py "$PBXPROJ" <<<"$EXPECTED"); then
    while IFS=$'\t' read -r file phase target; do
      [[ -n "$file" ]] && PROBLEMS+="$file is not in $PBXPROJ; add it to the $phase build phase of the $target target."$'\n'
    done <<<"$MISSING"
  else
    echo "Could not read $PBXPROJ (is plutil installed?); skipping its check." >&2
  fi
fi

if [[ ${#SWIFT_FILES[@]} -gt 0 ]]; then
  if command -v swiftlint >/dev/null 2>&1; then
    # Without --force-exclude, SwiftLint would lint a file passed by name even if .swiftlint.yml excludes it
    LINT_ARGS=(--quiet --force-exclude)

    $FIX && swiftlint --fix "${LINT_ARGS[@]}" "${SWIFT_FILES[@]}" >/dev/null 2>&1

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

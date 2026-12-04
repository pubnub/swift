#!/bin/bash
#
# SessionStart hook: warns once per session when a tool the other hooks need is missing.
#
# Those hooks skip silently without their tools, so that they never block on their own failures. This hook
# makes the skip visible: it shows the user a warning and tells Claude which checks to run by hand.
# Silent when every tool is installed. Builds its JSON output without jq, because jq may be the missing tool.

MISSING=()
ACTIONS=()

if ! command -v jq >/dev/null 2>&1; then
  MISSING+=("jq")
  ACTIONS+=("run Scripts/check-swift-changes.sh and swift build --build-tests before finishing")
fi
if ! command -v swiftlint >/dev/null 2>&1; then
  MISSING+=("swiftlint")
  ACTIONS+=("SwiftLint cannot run, so tell the user their Swift changes are unlinted")
fi
if ! command -v python3 >/dev/null 2>&1; then
  MISSING+=("python3")
  ACTIONS+=("do not edit Tests/PubNubContractTests/Features/ or the release-bot version fields in .github/workflows/release/versions.json, and check by hand that new files are in PubNub.xcodeproj")
fi

[[ ${#MISSING[@]} -eq 0 ]] && exit 0

join() {
  local IFS="$1"
  shift
  echo "$*"
}

TOOLS=$(join "," "${MISSING[@]}" | sed 's/,/, /g')
STEPS=$(join ";" "${ACTIONS[@]}" | sed 's/;/; /g')

printf '{"systemMessage":"%s","hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' \
  "Not installed: $TOOLS. Some repository hooks skip their checks until installed (see AGENTS.md, Tooling)." \
  "Repository hooks are skipping checks; not installed: $TOOLS. Until installed: $STEPS."
exit 0

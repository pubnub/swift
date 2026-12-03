#!/bin/bash
#
# Claude Code wrapper around Scripts/check-swift-changes.sh (SwiftLint and PubNub.xcodeproj registration).
#
#   - PostToolUse (Edit|Write): checks the edited file.
#   - Stop: checks every file changed against HEAD, which also covers files changed through Bash.
#
# Stays silent unless Claude has to act:
#   - Prints the problems on stderr with exit 2 when a check fails.
#   - Never blocks on its own failures (missing jq or script), and exits 0 at once when stop_hook_active is set, to avoid an endless fix loop; the next turn reports again.

INPUT=$(cat)

command -v jq >/dev/null 2>&1 || exit 0

ROOT="${CLAUDE_PROJECT_DIR:-$PWD}"
SCRIPT="$ROOT/Scripts/check-swift-changes.sh"

[[ -x "$SCRIPT" ]] || exit 0

case "$(jq -r '.hook_event_name // empty' <<<"$INPUT")" in
  Stop)
    [[ "$(jq -r '.stop_hook_active // false' <<<"$INPUT")" == "true" ]] && exit 0
    OUTPUT=$("$SCRIPT")
    STATUS=$?
    ;;
  *)
    FILE_PATH=$(jq -r '.tool_input.file_path // empty' <<<"$INPUT")
    [[ -n "$FILE_PATH" && -f "$FILE_PATH" ]] || exit 0
    OUTPUT=$("$SCRIPT" "$FILE_PATH")
    STATUS=$?
    ;;
esac

if [[ $STATUS -ne 0 && -n "$OUTPUT" ]]; then
  {
    echo "Fix these problems (the edit is already applied; re-read files SwiftLint reformatted):"
    echo "$OUTPUT"
  } >&2
  exit 2
fi

exit 0

#!/bin/bash
#
# Claude Code wrapper around Scripts/check-swift-changes.sh (SwiftLint and PubNub.xcodeproj registration).
#
#   - PostToolUse (Edit|Write): checks the edited file and applies `swiftlint --fix` to it.
#   - Stop: checks files changed during the turn, including through Bash (see turn-changes.sh). Report-only.
#
# Stays silent unless Claude has to act:
#   - Prints the problems on stderr with exit 2 when a check fails.
#   - Never blocks on its own failures (missing jq or script), and exits 0 at once when stop_hook_active is set, to avoid an endless fix loop; the next turn reports again.

INPUT=$(cat)
FILE_PATH=""

command -v jq >/dev/null 2>&1 || exit 0

ROOT="${CLAUDE_PROJECT_DIR:-$PWD}"
SCRIPT="$ROOT/Scripts/check-swift-changes.sh"

[[ -x "$SCRIPT" ]] || exit 0
cd "$ROOT" || exit 0

case "$(jq -r '.hook_event_name // empty' <<<"$INPUT")" in
  Stop)
    [[ "$(jq -r '.stop_hook_active // false' <<<"$INPUT")" == "true" ]] && exit 0

    # shellcheck source=turn-changes.sh
    source "$(dirname "$0")/turn-changes.sh" || exit 0
    FILES=()
    while IFS= read -r file; do
      FILES+=("$file")
    done < <(turn_changed_files "$(jq -r '.session_id // empty' <<<"$INPUT")")
    [[ ${#FILES[@]} -gt 0 ]] || exit 0

    OUTPUT=$("$SCRIPT" --no-fix "${FILES[@]}")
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
    if [[ -n "$FILE_PATH" ]]; then
      echo "Fix these problems (the edit is already applied; re-read files SwiftLint reformatted):"
    else
      echo "Fix these problems in files changed during this turn:"
    fi
    echo "$OUTPUT"
  } >&2
  exit 2
fi

exit 0

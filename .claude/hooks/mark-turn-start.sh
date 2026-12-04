#!/bin/bash
#
# UserPromptSubmit hook: records the start of each turn (see turn-changes.sh), so that the Stop hooks check only files
# changed during the turn. Always silent; never blocks the prompt.

INPUT=$(cat)

command -v jq >/dev/null 2>&1 || exit 0
cd "${CLAUDE_PROJECT_DIR:-$PWD}" || exit 0

# shellcheck source=turn-changes.sh
source "$(dirname "$0")/turn-changes.sh" || exit 0

turn_start "$(jq -r '.session_id // empty' <<<"$INPUT")"
exit 0

#!/bin/bash
#
# Sourced by the hooks, not registered itself: tracks which files changed during the current turn, so that Stop hooks
# check Claude's work and not changes the user made before the turn.
#
#   - mark-turn-start.sh (UserPromptSubmit) calls turn_start, which writes a marker file per session. Its mtime is
#     the turn start; its content is the list of files already deleted at that point.
#   - Stop hooks call turn_changed_files and turn_deleted_files.
#
# Limitation: files the user edits by hand while a turn runs count as changed during the turn.
# Without a marker (for example, the first turn after the hooks were installed), every changed file counts.

# Prints the marker path for the session ID in $1.
turn_marker() {
  local session=${1//[^A-Za-z0-9_-]/}
  echo "${TMPDIR:-/tmp}/pubnub-swift-hooks/${session:-unknown}.turn"
}

# Marks the start of a turn for the session ID in $1. Run from the repository root.
turn_start() {
  local marker
  marker=$(turn_marker "$1")
  mkdir -p "$(dirname "$marker")" 2>/dev/null || return 0
  git ls-files --deleted 2>/dev/null | sort -u >"$marker"
}

# Prints the existing files, changed against HEAD or untracked, that were modified during the turn. Run from the repository root.
turn_changed_files() {
  local marker file
  marker=$(turn_marker "$1")

  {
    git diff --name-only --diff-filter=d HEAD
    git ls-files --others --exclude-standard
  } 2>/dev/null | sort -u | while IFS= read -r file; do
    [[ -f "$file" ]] || continue
    if [[ ! -f "$marker" || "$file" -nt "$marker" ]]; then
      echo "$file"
    fi
  done
}

# Prints the tracked files deleted during the turn. Run from the repository root.
turn_deleted_files() {
  local marker
  marker=$(turn_marker "$1")

  if [[ -f "$marker" ]]; then
    comm -13 "$marker" <(git ls-files --deleted 2>/dev/null | sort -u)
  else
    git ls-files --deleted 2>/dev/null
  fi
}

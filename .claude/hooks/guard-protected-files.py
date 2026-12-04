#!/usr/bin/env -S python3 -I
#
# PreToolUse hook (Edit|Write): blocks edits that AGENTS.md reserves for others.
#
#   - Tests/PubNubContractTests/Features/ is downloaded from the shared cross-SDK spec at CI time.
#   - Version fields listed in .github/workflows/release/versions.json are set by the release bot. Blocks only changing or removing a matched value.
#
# Blocks with the reason on stderr and exit 2. Never blocks on its own failures (bad input, unreadable files, an invalid pattern). Edits made through the shell are not covered.

import json
import os
import re
import sys
from collections import Counter

CONTRACT_FEATURES = "Tests/PubNubContractTests/Features/"
VERSIONS_FILE = ".github/workflows/release/versions.json"


def block(message):
    print(message, file=sys.stderr)
    sys.exit(2)


def edited_text(tool_name, tool_input, before):
    if tool_name == "Write":
        return tool_input.get("content", "")

    old, new = tool_input.get("old_string", ""), tool_input.get("new_string", "")
    return before.replace(old, new) if tool_input.get("replace_all") else before.replace(old, new, 1)


def main():
    payload = json.load(sys.stdin)
    tool_name = payload.get("tool_name")
    tool_input = payload.get("tool_input") or {}
    root = os.path.realpath(os.environ.get("CLAUDE_PROJECT_DIR") or os.getcwd())
    path = os.path.realpath(tool_input.get("file_path") or "")

    if not path.startswith(root + os.sep):
        return
    relative = os.path.relpath(path, root)

    if relative.startswith(CONTRACT_FEATURES):
        block(f"{CONTRACT_FEATURES} is downloaded from the shared cross-SDK spec at CI time; never edit it (see AGENTS.md).")

    with open(os.path.join(root, VERSIONS_FILE)) as versions:
        patterns = [entry["pattern"] for entry in json.load(versions).get(relative, [])]
    if not patterns:
        return

    try:
        with open(path) as current:
            before = current.read()
    except FileNotFoundError:
        before = ""
    after = edited_text(tool_name, tool_input, before)

    for pattern in patterns:
        # Block only when an existing value changes or disappears; adding a value (such as a new target in
        # project.pbxproj) leaves the release bot's values intact
        removed = Counter(re.findall(pattern, before, re.MULTILINE)) - Counter(re.findall(pattern, after, re.MULTILINE))
        if removed:
            block(
                f"{relative}: the value matching `{pattern}` is set by the release bot ({VERSIONS_FILE}); "
                "leave it unchanged."
            )


try:
    main()
except SystemExit:
    raise
except Exception:  # noqa: BLE001 - a broken guard must never block an edit
    sys.exit(0)

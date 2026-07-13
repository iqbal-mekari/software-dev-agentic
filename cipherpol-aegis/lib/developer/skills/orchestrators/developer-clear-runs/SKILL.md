---
name: developer-clear-runs
description: Remove all strategist run state from .claude/agentic-state/developer/feature-plans/. Clears stale state.json and stateholder-contract.md artifacts left by feature-strategist and other strategists.
user-invocable: true
disable-model-invocation: true
allowed-tools: Bash
---

Remove all run state artifacts from `.claude/agentic-state/developer/feature-plans/`.

## What this clears

`.claude/agentic-state/developer/feature-plans/` holds per-feature strategist state written during a session:
- `state.json` — completed phases and artifact paths
- `stateholder-contract.md` — shared context passed between workers

Stale entries from completed or abandoned sessions accumulate here and can cause strategists to skip phases they've already recorded as done, even in a fresh session on a new feature.

## Steps

1. Find the project root:
```bash
PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)"
[ -n "$PROJECT_ROOT" ] || { echo "Not inside a git repository — cd into your project first."; exit 1; }
TARGET_DIR="$PROJECT_ROOT/.claude/agentic-state/developer/feature-plans"
```

2. List what will be removed (show the user before deleting):
```bash
ls "$TARGET_DIR/" 2>/dev/null || echo "(feature-plans/ is already empty)"
```

3. Ask the user to confirm if any entries are listed. If the directory is already empty, report that and stop.

4. Remove all run subdirectories — guard against an empty/unexpected path before the destructive step:
```bash
case "$TARGET_DIR" in
  */.claude/agentic-state/developer/feature-plans) ;;
  *) echo "Error: refusing to rm -rf '$TARGET_DIR' (unexpected path)"; exit 1 ;;
esac
rm -rf "$TARGET_DIR"/*/
```

5. Confirm the directory is now empty:
```bash
ls "$TARGET_DIR/" && echo "(done)" || echo "(done — feature-plans/ is now empty)"
```

Report how many entries were removed.

## Note

This does not touch `.claude/agentic-state/.session-id`, which is managed by the `require-feature-strategist` hook automatically.

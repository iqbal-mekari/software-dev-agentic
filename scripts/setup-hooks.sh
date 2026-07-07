#!/usr/bin/env bash
# scripts/setup-hooks.sh
# Installs the repo pre-commit hook into .git/hooks via symlink, so the hook
# auto-updates whenever scripts/hooks/pre-commit changes.
#
# Usage:
#   scripts/setup-hooks.sh            # install (refuses to clobber a foreign hook)
#   scripts/setup-hooks.sh --force    # back up an existing hook to pre-commit.bak, then install

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOOK_SRC="$ROOT/scripts/hooks/pre-commit"
HOOK_DST="$ROOT/.git/hooks/pre-commit"

FORCE=0
for arg in "$@"; do
  case "$arg" in
    --force)   FORCE=1 ;;
    --help|-h) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *)         echo "Error: unknown argument '$arg' (try --help)" >&2; exit 2 ;;
  esac
done

[ -d "$ROOT/.git" ] || { echo "Error: $ROOT is not a git repository" >&2; exit 1; }
[ -f "$HOOK_SRC" ] || { echo "Error: missing $HOOK_SRC" >&2; exit 1; }

if [ -e "$HOOK_DST" ] && [ ! -L "$HOOK_DST" ]; then
  if [ "$FORCE" -eq 1 ]; then
    mv "$HOOK_DST" "$HOOK_DST.bak"
    echo "Backed up existing hook to .git/hooks/pre-commit.bak"
  else
    echo "Error: .git/hooks/pre-commit already exists and is not a symlink." >&2
    echo "Inspect it, then rerun with --force to back it up and replace." >&2
    exit 1
  fi
fi

chmod +x "$HOOK_SRC"
ln -sf "$HOOK_SRC" "$HOOK_DST"

echo "Installed pre-commit hook → scripts/hooks/pre-commit"
echo "On each commit it updates reference-doc section counts and runs scripts/validate.sh --staged."
echo "Bypass in emergencies with: git commit --no-verify"

#!/usr/bin/env bash
# build-plugin.sh
# Discovers plugins via */plugin/build.sh in each module dir and runs them.
#
# Usage:
#   scripts/build-plugin.sh                  # build all plugins
#   scripts/build-plugin.sh --target=cipherpol-aegis
#   scripts/build-plugin.sh --list           # list available plugin names
#
# Output: dist/plugins/<plugin-name>/
# Test:   claude --plugin-dir dist/plugins/cipherpol-aegis

set -euo pipefail

export SUBMODULE="$(cd "$(dirname "$0")/.." && pwd)"
export VERSION="$(cat "$SUBMODULE/VERSION")"

# ── Args ──────────────────────────────────────────────────────────────────────

usage() {
  cat <<USAGE
Usage: scripts/build-plugin.sh [--target=<plugin-name>] [--list] [--help]

  (no args)               build all plugins
  --target=<plugin-name>  build one plugin (see --list for names)
  --list                  list available plugin names and exit
  --help, -h              show this help

Output: dist/plugins/<plugin-name>/
Test:   claude --plugin-dir dist/plugins/cipherpol-aegis
USAGE
}

# Resolve a plugin's name from its build.config.json — loudly, no guessing.
plugin_name_for() {
  local config="$1"
  if [ ! -f "$config" ]; then
    echo "Error: missing $config" >&2
    exit 1
  fi
  python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['name'])" "$config" 2>/dev/null \
    || { echo "Error: cannot read 'name' from $config" >&2; exit 1; }
}

TARGET=""
LIST=0
for arg in "$@"; do
  case "$arg" in
    --target=*)   TARGET="${arg#--target=}" ;;
    --list)       LIST=1 ;;
    --help|-h)    usage; exit 0 ;;
    --platform=*) echo "Error: --platform belongs to scripts/install-plugin.sh. Use --target=<plugin-name>, or no flag to build all." >&2; exit 2 ;;
    *)            echo "Error: unknown argument '$arg'" >&2; usage >&2; exit 2 ;;
  esac
done

if [ "$LIST" -eq 1 ]; then
  for config in "$SUBMODULE"/*/plugin/build.config.json; do
    [ -f "$config" ] || continue
    plugin_name_for "$config"
  done
  exit 0
fi

# ── Discover and run ──────────────────────────────────────────────────────────

ran=0
for build_script in "$SUBMODULE"/*/plugin/build.sh; do
  [ -f "$build_script" ] || continue
  plugin_dir="$(dirname "$build_script")"
  plugin_name="$(plugin_name_for "$plugin_dir/build.config.json")"
  if [ -n "$TARGET" ] && [ "$plugin_name" != "$TARGET" ]; then
    continue
  fi
  chmod +x "$build_script"
  bash "$build_script"
  ran=$((ran + 1))
done

if [ "$ran" -eq 0 ]; then
  if [ -n "$TARGET" ]; then
    echo "Error: no plugin named '$TARGET' found" >&2
    available=$(for d in "$SUBMODULE"/*/plugin/build.config.json; do plugin_name_for "$d"; done | tr '\n' ' ')
    echo "Available: $available" >&2
  else
    echo "Error: no plugins found (expected */plugin/build.sh)" >&2
  fi
  exit 1
fi

echo ""
echo "Done. Version: $VERSION"
echo ""
echo "Next steps:"
echo "  Test locally:  claude --plugin-dir dist/plugins/cipherpol-aegis"
echo "  Distribute:    git add dist/plugins/ .claude-plugin/marketplace.json && git commit -m 'chore(plugin): build $VERSION'"

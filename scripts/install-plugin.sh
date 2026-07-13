#!/usr/bin/env bash
# install-plugin.sh — Add the cipherpol marketplace and install cipherpol-aegis + cipherpol-8
# into the project in the current working directory.
#
# Usage:
#   scripts/install-plugin.sh                       # auto-detect platform from codebase markers
#   scripts/install-plugin.sh --platform=ios-swift  # explicit platform id
#
# Config is written to the committed .claude/settings.json by default (team-shared);
# use --local for a personal override in .claude/settings.local.json (gitignored).

set -euo pipefail

SCRIPTS="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPTS/.." && pwd)"
REPO="hndhr/software-dev-agentic"
MARKETPLACE="cipherpol"
PLATFORMS_FILE="$REPO_ROOT/cipherpol.json"
PROJECT_ROOT="$PWD"

# ── Args ──────────────────────────────────────────────────────────────────────

usage() {
  cat <<USAGE
Usage: scripts/install-plugin.sh [--platform=<id>] [--project=<id>] [--local] [--dry-run] [--help]

  --platform=<id>   platform id from cipherpol.json (omit to auto-detect from
                    codebase markers in the current directory)
  --project=<id>    project id (default: current directory name)
  --local           write env + budget config to .claude/settings.local.json
                    (personal, gitignored) instead of the committed
                    .claude/settings.json (team default)
  --dry-run         print detection results and planned actions, change nothing
  --help, -h        show this help

Run from the root of the target project. Available platform/project ids:
cipherpol.json in the repo root (or run with an unknown --platform to list them).
USAGE
}

PLATFORM_ID=""
PROJECT_ID=""
LOCAL=0
DRY_RUN=0
for arg in "$@"; do
  case "$arg" in
    --platform=*)
      PLATFORM_ID="${arg#--platform=}"
      if [ -z "$PLATFORM_ID" ]; then
        echo "Error: --platform requires a non-empty value" >&2
        usage >&2
        exit 2
      fi
      ;;
    --project=*)
      PROJECT_ID="${arg#--project=}"
      if [ -z "$PROJECT_ID" ]; then
        echo "Error: --project requires a non-empty value" >&2
        usage >&2
        exit 2
      fi
      ;;
    --local)      LOCAL=1 ;;
    --dry-run)    DRY_RUN=1 ;;
    --help|-h)    usage; exit 0 ;;
    *)            echo "Error: unknown argument '$arg'" >&2; usage >&2; exit 2 ;;
  esac
done

# ── Detect platform when not given ────────────────────────────────────────────
# Markers come from cipherpol.json detection_markers — the single source of
# truth (mirrored by the aegis-detect-platform skill). Registry order is the
# precedence order: flutter first, since Flutter repos contain android/ios
# subprojects. Matching is root-level only (glob matches dirs, e.g. *.xcodeproj).

if [ -z "$PLATFORM_ID" ]; then
  DETECT_OUT="$(python3 - "$PLATFORMS_FILE" "$PROJECT_ROOT" <<'PYEOF'
import glob, json, os, sys
registry_path, root = sys.argv[1], sys.argv[2]
data = json.load(open(registry_path))
matches = []  # [(id, marker_that_hit)] in registry order
for p in data["platforms"]:
    for marker in p["detection_markers"]:
        if glob.glob(os.path.join(root, marker)):
            matches.append((p["id"], marker))
            break
if not matches:
    print(f"Error: --platform not given and no platform detected in {root}.", file=sys.stderr)
    print("Markers checked (from cipherpol.json):", file=sys.stderr)
    for p in data["platforms"]:
        print(f"  {p['id']:<16} {', '.join(p['detection_markers'])}", file=sys.stderr)
    print("Re-run with --platform=<id>.", file=sys.stderr)
    sys.exit(1)
pid, marker = matches[0]
others = "; ".join(f"{i} ({m})" for i, m in matches[1:])
print(f"{pid}\t{marker}\t{others}")
PYEOF
)"
  PLATFORM_ID="$(printf '%s' "$DETECT_OUT" | cut -f1)"
  DETECTED_MARKER="$(printf '%s' "$DETECT_OUT" | cut -f2)"
  OTHER_MATCHES="$(printf '%s' "$DETECT_OUT" | cut -f3)"
  echo "Detected platform: $PLATFORM_ID (marker: $DETECTED_MARKER)"
  if [ -n "$OTHER_MATCHES" ]; then
    echo "Note: other platforms also matched: $OTHER_MATCHES"
    echo "      Registry-order precedence applied ($PLATFORM_ID first). Override with --platform=<id>."
  fi
fi

# ── Validate platform + resolve KMS id + label ───────────────────────────────
# One invocation returns both fields (tab-separated) instead of parsing
# cipherpol.json twice. Values are passed via argv (never interpolated into
# the Python source) so a platform id containing a quote can't break/steer it.

PLATFORM_OUT="$(python3 - "$PLATFORMS_FILE" "$PLATFORM_ID" <<'PYEOF'
import json, sys
registry_path, platform_id = sys.argv[1], sys.argv[2]
data = json.load(open(registry_path))
match = next((p for p in data['platforms'] if p['id'] == platform_id), None)
if not match:
    ids = [p['id'] for p in data['platforms']]
    print(f'Error: unknown platform "{platform_id}". Available: {ids}', file=sys.stderr)
    sys.exit(1)
print(f"{match['kms_id']}\t{match['label']}")
PYEOF
)" || exit 1
KMS_ID="$(printf '%s' "$PLATFORM_OUT" | cut -f1)"
PLATFORM_LABEL="$(printf '%s' "$PLATFORM_OUT" | cut -f2)"

# ── Resolve project id + kms_id ───────────────────────────────────────────────

if [ -z "$PROJECT_ID" ]; then
  PROJECT_ID="$(basename "$PROJECT_ROOT")"
  echo ""
  echo "No --project specified, using directory name: $PROJECT_ID"
fi

# Resolve project kms_id (falls back to project id if not in known list)
PROJECT_KMS_ID="$(python3 - "$PLATFORMS_FILE" "$PROJECT_ID" <<'PYEOF'
import json, sys
registry_path, project_id = sys.argv[1], sys.argv[2]
data = json.load(open(registry_path))
match = next((p for p in data['projects'] if p['id'] == project_id), None)
if not match:
    known = [(p['id'], p.get('kms_id', p['id']), p['label']) for p in data['projects']]
    print(f'Note: "{project_id}" is not in the known projects list in cipherpol.json.', file=sys.stderr)
    print(f'      Known: {[p[0] for p in known]}', file=sys.stderr)
    print('      Add it to cipherpol.json if this is a permanent project.', file=sys.stderr)
    print(project_id)
else:
    print(match.get('kms_id', match['id']))
PYEOF
)" || PROJECT_KMS_ID="$PROJECT_ID"

echo ""
echo "Platform: $PLATFORM_LABEL ($PLATFORM_ID → kms: $KMS_ID)"
echo "Project:  $PROJECT_ID (kms: $PROJECT_KMS_ID)"

# ── Settings target ───────────────────────────────────────────────────────────

if [ "$LOCAL" -eq 1 ]; then
  SETTINGS_TARGET="$PROJECT_ROOT/.claude/settings.local.json"
  SETTINGS_LABEL=".claude/settings.local.json"
else
  SETTINGS_TARGET="$PROJECT_ROOT/.claude/settings.json"
  SETTINGS_LABEL=".claude/settings.json"
fi

# ── Dry run — print planned actions, change nothing ───────────────────────────

if [ "$DRY_RUN" -eq 1 ]; then
  GITIGNORE="$PROJECT_ROOT/.gitignore"
  grep -qs 'agentic-state' "$GITIGNORE" 2>/dev/null \
    && GI_STATE="skip  (already present)" || GI_STATE="patch"
  grep -qsF '.claude/settings.local.json' "$GITIGNORE" 2>/dev/null \
    && GI_LOCAL="skip  (already present)" || GI_LOCAL="patch"
  PLUGIN_CACHE="$HOME/.claude/plugins/cache/$MARKETPLACE/cipherpol-8"
  LATEST_VERSION="$({ ls "$PLUGIN_CACHE" 2>/dev/null || true; } | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)"
  if [ -n "$LATEST_VERSION" ] && [ -f "$PLUGIN_CACHE/$LATEST_VERSION/kms/server.sh" ]; then
    MCP_STATE="patch (mcpServers.cp8 → version-agnostic launcher)"
  else
    MCP_STATE="skip  (cipherpol-8 not in plugin cache yet)"
  fi
  echo ""
  echo "DRY RUN — no changes made. Planned actions:"
  echo "  1. claude plugin marketplace add $REPO"
  echo "  2. claude plugin install cipherpol-aegis@$MARKETPLACE --scope project"
  echo "  3. claude plugin install cipherpol-8@$MARKETPLACE --scope project"
  echo "  4. patch $SETTINGS_LABEL  env.CIPHERPOL_PLATFORM=$KMS_ID  env.CIPHERPOL_PROJECT=$PROJECT_KMS_ID  skillListingBudgetFraction=0.03"
  echo "  5. write/patch CLAUDE.md managed section  (Platform: $PLATFORM_ID · Project: $PROJECT_ID)"
  echo "  6. $GI_STATE .gitignore  .claude/agentic-state/"
  echo "  7. $GI_LOCAL .gitignore  .claude/settings.local.json"
  echo "  8. $MCP_STATE .mcp.json"
  exit 0
fi

# ── Marketplace + plugins ─────────────────────────────────────────────────────

if ! command -v claude >/dev/null 2>&1; then
  echo "Error: 'claude' CLI not found on PATH — install Claude Code first: https://claude.com/claude-code" >&2
  exit 1
fi

# These calls are soft: `claude plugin ...` exits nonzero if the marketplace or
# plugin is already installed, which would otherwise abort the whole script
# under `set -e` even though everything past this point (settings/CLAUDE.md/
# .gitignore/.mcp.json patching) is idempotent and safe to run regardless.
soft_claude_plugin() {
  if ! claude "$@"; then
    echo "Note: 'claude $*' already installed or install failed — continuing; run 'claude plugin list' to verify" >&2
  fi
}

echo ""
echo "Adding marketplace: $MARKETPLACE → $REPO"
soft_claude_plugin plugin marketplace add "$REPO"

echo ""
echo "Installing cipherpol-aegis (scope: project)"
soft_claude_plugin plugin install "cipherpol-aegis@${MARKETPLACE}" --scope project

echo ""
echo "Installing cipherpol-8 (scope: project)"
soft_claude_plugin plugin install "cipherpol-8@${MARKETPLACE}" --scope project

# ── settings — CIPHERPOL env + skillListingBudgetFraction ─────────────────────

echo ""
mkdir -p "$PROJECT_ROOT/.claude"

python3 - "$SETTINGS_TARGET" "$KMS_ID" "$PROJECT_KMS_ID" "$SETTINGS_LABEL" <<'PYEOF'
import json, os, sys
path, kms_id, project_kms_id, label = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
data = {}
if os.path.exists(path):
    with open(path) as f:
        data = json.load(f)
data.setdefault("env", {})["CIPHERPOL_PLATFORM"] = kms_id
data["env"]["CIPHERPOL_PROJECT"] = project_kms_id
data["skillListingBudgetFraction"] = 0.03
with open(path, "w") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
print(f"patch {label} (CIPHERPOL_PLATFORM={kms_id}, CIPHERPOL_PROJECT={project_kms_id})")
PYEOF

# ── CLAUDE.md — managed section ───────────────────────────────────────────────

echo ""
CLAUDE_MD="$PROJECT_ROOT/CLAUDE.md"
BEGIN_MARKER="<!-- BEGIN software-dev-agentic -->"
END_MARKER="<!-- END software-dev-agentic -->"
MANAGED_BLOCK="$BEGIN_MARKER
**Platform:** $PLATFORM_ID
**Project:** $PROJECT_ID
$END_MARKER"

if [ ! -f "$CLAUDE_MD" ]; then
  printf '%s\n' "$MANAGED_BLOCK" > "$CLAUDE_MD"
  echo "write CLAUDE.md (created with managed section)"
elif grep -qF "$BEGIN_MARKER" "$CLAUDE_MD"; then
  python3 - "$CLAUDE_MD" "$MANAGED_BLOCK" <<'PYEOF'
import re, sys
path, block = sys.argv[1], sys.argv[2]
with open(path) as f:
    content = f.read()
content = re.sub(
    r'<!-- BEGIN software-dev-agentic -->.*?<!-- END software-dev-agentic -->',
    lambda m: block, content, flags=re.DOTALL,
)
with open(path, 'w') as f:
    f.write(content)
print('patch CLAUDE.md (managed section updated)')
PYEOF
else
  printf '\n%s\n' "$MANAGED_BLOCK" >> "$CLAUDE_MD"
  echo "patch CLAUDE.md (managed section appended)"
fi

# ── .gitignore — agentic-state + personal settings ────────────────────────────

echo ""
GITIGNORE="$PROJECT_ROOT/.gitignore"
if grep -qs 'agentic-state' "$GITIGNORE" 2>/dev/null; then
  echo "skip  .gitignore (agentic-state/ already present)"
else
  printf '\n# Claude Code — agentic state\n.claude/agentic-state/\n' >> "$GITIGNORE"
  echo "patch .gitignore (added agentic-state/)"
fi
if grep -qsF '.claude/settings.local.json' "$GITIGNORE" 2>/dev/null; then
  echo "skip  .gitignore (settings.local.json already present)"
else
  printf '.claude/settings.local.json\n' >> "$GITIGNORE"
  echo "patch .gitignore (added settings.local.json)"
fi

# ── .mcp.json — KMS MCP server ────────────────────────────────────────────────

echo ""
PLUGIN_CACHE="$HOME/.claude/plugins/cache/$MARKETPLACE/cipherpol-8"
LATEST_VERSION="$({ ls "$PLUGIN_CACHE" 2>/dev/null || true; } | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)"

if [ -n "$LATEST_VERSION" ] && [ -f "$PLUGIN_CACHE/$LATEST_VERSION/kms/server.sh" ]; then
  PROJECT_MCP="$PROJECT_ROOT/.mcp.json"
  KMS_CMD="latest=\$(ls \"$PLUGIN_CACHE\" 2>/dev/null | sort -t. -k1,1n -k2,2n -k3,3n | tail -1) && exec bash \"$PLUGIN_CACHE/\$latest/kms/server.sh\""
  python3 - "$PROJECT_MCP" "$KMS_CMD" <<'PYEOF'
import json, sys, os
mcp_path, kms_cmd = sys.argv[1], sys.argv[2]
data = {}
if os.path.exists(mcp_path):
    with open(mcp_path) as f:
        data = json.load(f)
data.setdefault("mcpServers", {})["cp8"] = {
    "command": "bash",
    "args": ["-c", kms_cmd]
}
with open(mcp_path, "w") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
print("patch .mcp.json (cp8 → version-agnostic launcher)")
PYEOF
else
  echo "skip  .mcp.json (cipherpol-8 not found in plugin cache — re-run after install completes)"
fi

# ── Done ──────────────────────────────────────────────────────────────────────

echo ""
echo "Done. $PLATFORM_LABEL · $PROJECT_ID configured."
echo ""
echo "Next steps:"
echo "  1. Restart Claude Code so the plugins load"
echo "  2. Verify the install with /aegis-installer-doctor"
echo "  3. Check KMS health anytime with /aegis-cipherpol-status"
echo "  4. Start with: /developer-build-feature"

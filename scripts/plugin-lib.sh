#!/usr/bin/env bash
# scripts/plugin-lib.sh
# Shared build helpers sourced by */plugin/build.sh.
# Expects $SUBMODULE, $VERSION, $PLUGIN_DIR, and $out to be set by the caller.
# All helpers fail loudly: zero-match patterns, name collisions, and empty
# copies are hard errors, never silent skips.

# Force byte-order collation for every `sort` in this file and in the
# build.sh scripts that source it — output must not depend on the operator's
# locale (C vs en_US.UTF-8 sort differently, e.g. on case and punctuation).
export LC_ALL=C

# ── Config helpers ────────────────────────────────────────────────────────────
# Values are passed via argv (never interpolated into the Python source) so a
# path or key containing a quote can't break/steer the generated code — same
# pattern as write_manifest/update_marketplace below.

# Read a top-level string field from build.config.json
config_field() {
  python3 -c "
import json, sys
d = json.load(open(sys.argv[1]))
print(d.get(sys.argv[2], ''))
" "$PLUGIN_DIR/build.config.json" "$1"
}

# Like config_field, but a missing/empty value or unparseable JSON is fatal.
config_field_required() {
  local key="$1" val
  if ! val="$(config_field "$key" 2>/dev/null)"; then
    echo "Error: cannot parse $PLUGIN_DIR/build.config.json" >&2
    exit 1
  fi
  if [ -z "$val" ]; then
    echo "Error: '$key' missing or empty in $PLUGIN_DIR/build.config.json" >&2
    exit 1
  fi
  printf '%s\n' "$val"
}

# Read an include array (list of glob patterns) for a given key
config_include() {
  python3 -c "
import json, sys
d = json.load(open(sys.argv[1]))
for p in d.get('include', {}).get(sys.argv[2], []):
    print(p)
" "$PLUGIN_DIR/build.config.json" "$1"
}

# ── Standard include processors ───────────────────────────────────────────────

# Copy all .md files matching include.agents patterns — flattened into out/agents/
# Patterns may contain shell globs (e.g. cipherpol-aegis/lib/*/agents) — unquoted expansion handles them.
# A duplicate basename across matched dirs is a hard error (flattening would silently overwrite).
copy_agents() {
  mkdir -p "$out/agents"
  local count=0 npatterns=0 pattern dir src base dest matched
  local src_map="$out/.agent-sources.tmp"
  : > "$src_map"
  while IFS= read -r pattern; do
    npatterns=$((npatterns + 1))
    matched=0
    for dir in $SUBMODULE/$pattern; do
      [ -d "$dir" ] || continue
      matched=1
      while IFS= read -r src; do
        base="$(basename "$src")"
        dest="$out/agents/$base"
        if [ -e "$dest" ]; then
          echo "Error: duplicate agent basename '$base':" >&2
          echo "  existing: $(grep -m1 "^$base " "$src_map" | cut -d' ' -f2-)" >&2
          echo "  new:      $src" >&2
          rm -f "$src_map"
          exit 1
        fi
        cp "$src" "$dest"
        echo "$base $src" >> "$src_map"
        count=$((count + 1))
      done < <(find "$dir" -name "*.md" -type f | sort)
    done
    if [ "$matched" -eq 0 ]; then
      echo "Error: include.agents pattern '$pattern' matched no directories" >&2
      exit 1
    fi
  done < <(config_include "agents")
  rm -f "$src_map"
  if [ "$npatterns" -gt 0 ] && [ "$count" -eq 0 ]; then
    echo "Error: 0 agent files copied — check include.agents in $PLUGIN_DIR/build.config.json" >&2
    exit 1
  fi
  echo "  agents       $count files (flat)"
}

# Copy all skill dirs matching include.skills patterns into out/skills/
# A duplicate skill dir name across matched patterns is a hard error.
copy_skills() {
  mkdir -p "$out/skills"
  local count=0 npatterns=0 pattern skill_dir name matched
  local src_map="$out/.skill-sources.tmp"
  : > "$src_map"
  while IFS= read -r pattern; do
    npatterns=$((npatterns + 1))
    matched=0
    for skill_dir in $SUBMODULE/$pattern; do
      [ -d "$skill_dir" ] || continue
      matched=1
      [ -f "$skill_dir/SKILL.md" ] || continue  # skip grouping dirs (orchestrators/, procedures/)
      name="$(basename "$skill_dir")"
      if [ -d "$out/skills/$name" ]; then
        echo "Error: duplicate skill name '$name':" >&2
        echo "  existing: $(grep -m1 "^$name " "$src_map" | cut -d' ' -f2-)" >&2
        echo "  new:      $skill_dir" >&2
        rm -f "$src_map"
        exit 1
      fi
      cp -r "$skill_dir" "$out/skills/$name"
      echo "$name $skill_dir" >> "$src_map"
      count=$((count + 1))
    done
    if [ "$matched" -eq 0 ]; then
      echo "Error: include.skills pattern '$pattern' matched no directories" >&2
      exit 1
    fi
  done < <(config_include "skills")
  rm -f "$src_map"
  if [ "$npatterns" -gt 0 ] && [ "$count" -eq 0 ]; then
    echo "Error: 0 skill dirs copied — check include.skills in $PLUGIN_DIR/build.config.json" >&2
    exit 1
  fi
  echo "  skills       $count dirs"
}

# Copy reference dirs matching include.reference patterns into out/reference/<persona>/
# e.g. cipherpol-aegis/lib/aegis/reference/** -> out/reference/aegis/**
copy_reference() {
  mkdir -p "$out/reference"
  local count pattern ref_dir persona matched
  while IFS= read -r pattern; do
    matched=0
    for ref_dir in $SUBMODULE/$pattern; do
      [ -d "$ref_dir" ] || continue
      matched=1
      find "$ref_dir" -mindepth 1 -type f -name "*.md" -print -quit | grep -q . || continue  # skip empty
      persona="$(basename "$(dirname "$ref_dir")")"
      mkdir -p "$out/reference/$persona"
      cp -r "$ref_dir"/. "$out/reference/$persona/"
    done
    if [ "$matched" -eq 0 ]; then
      echo "Error: include.reference pattern '$pattern' matched no directories" >&2
      exit 1
    fi
  done < <(config_include "reference")
  count=$(find "$out/reference" -name "*.md" 2>/dev/null | wc -l | tr -d ' ')
  echo "  reference    $count files"
}

# ── Safety ────────────────────────────────────────────────────────────────────

# Refuse to remove anything that is not a named dir directly under
# dist/plugins/. Guards against an empty name turning `rm -rf $path` into
# `rm -rf dist/plugins/`, and against a name containing '/' or '..' escaping
# dist/plugins/ entirely — a plain string-prefix check on $path would still
# pass a name like '../../etc' since glob patterns don't resolve '..'.
# Instead resolve the real parent directory of $path and require it to be
# exactly dist/plugins/. Shared by safe_clean_out (final plugin dir) and the
# atomic-build temp-dir helpers below (.tmp-<name>-<pid> dir).
safe_rm_under_plugins() { # path
  local path="$1" base parent resolved_parent resolved_plugins_dir
  base="$(basename -- "$path")"
  parent="$(dirname -- "$path")"
  case "$base" in
    ""|.|..|*/*)
      echo "Error: refusing to rm -rf '$path' (invalid dir name '$base')" >&2
      exit 1
      ;;
  esac
  resolved_plugins_dir="$(cd "$SUBMODULE/dist/plugins" 2>/dev/null && pwd -P)" \
    || { echo "Error: refusing to rm -rf '$path' ($SUBMODULE/dist/plugins missing)" >&2; exit 1; }
  resolved_parent="$(cd "$parent" 2>/dev/null && pwd -P)" \
    || { echo "Error: refusing to rm -rf '$path' (parent '$parent' does not exist)" >&2; exit 1; }
  if [ "$resolved_parent" != "$resolved_plugins_dir" ]; then
    echo "Error: refusing to rm -rf '$path' (expected \$SUBMODULE/dist/plugins/<name>)" >&2
    exit 1
  fi
  rm -rf "$path"
}

# Back-compat name: clean the final plugin dir ($out).
safe_clean_out() {
  safe_rm_under_plugins "$out"
}

# ── Atomic build directory ────────────────────────────────────────────────────
# dist/plugins/ is git-tracked, and each build writes agents/skills/manifest in
# stages that can fail partway (e.g. a duplicate basename). Building straight
# into dist/plugins/<name> would leave a half-written directory behind that
# `git add dist/plugins/` could commit. Instead build into a private temp dir
# under dist/plugins/, and only swap it into place on full success.
#
# Usage in a build.sh:
#   NAME="$(config_field_required name)"
#   plugin_build_start          # sets $out to a fresh temp dir, arms cleanup
#   ...write into $out...
#   plugin_build_finish         # atomically moves $out into dist/plugins/$NAME

_plugin_build_tmp=""

_plugin_build_cleanup() {
  [ -n "$_plugin_build_tmp" ] && safe_rm_under_plugins "$_plugin_build_tmp"
}

plugin_build_start() {
  if [ -z "${NAME:-}" ]; then
    echo "Error: plugin_build_start requires \$NAME to be set" >&2
    exit 1
  fi
  local plugins_dir
  plugins_dir="$(cd "$SUBMODULE/dist/plugins" 2>/dev/null && pwd -P)" \
    || { echo "Error: $SUBMODULE/dist/plugins missing" >&2; exit 1; }
  _plugin_build_tmp="$plugins_dir/.tmp-$NAME-$$"
  safe_rm_under_plugins "$_plugin_build_tmp"   # clear any stale leftover with this exact name
  mkdir -p "$_plugin_build_tmp"
  trap _plugin_build_cleanup EXIT
  out="$_plugin_build_tmp"
}

plugin_build_finish() {
  out="$SUBMODULE/dist/plugins/$NAME"
  safe_clean_out
  mv "$_plugin_build_tmp" "$out"
  trap - EXIT
  _plugin_build_tmp=""
}

# ── Manifest ──────────────────────────────────────────────────────────────────

write_manifest() {
  local name="$1" description="$2" author
  author="$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['owner']['name'])" "$SUBMODULE/.claude-plugin/marketplace.json")"
  mkdir -p "$out/.claude-plugin"
  python3 - "$out/.claude-plugin/plugin.json" "$name" "$description" "$VERSION" "$author" <<'PYEOF'
import json, sys
manifest_path, name, description, version, author = sys.argv[1:]
manifest = {
    "name": name,
    "description": description,
    "version": version,
    "author": {
        "name": author,
    },
}
with open(manifest_path, "w") as f:
    json.dump(manifest, f, indent=2)
    f.write("\n")
PYEOF
  echo "  manifest     ${name}@${VERSION}"
}

# ── Marketplace ───────────────────────────────────────────────────────────────

update_marketplace() {
  local name="$1" source="$2" description="$3"
  python3 - "$SUBMODULE/.claude-plugin/marketplace.json" "$name" "$source" "$description" "$VERSION" <<'PYEOF'
import json, sys
marketplace_path, name, source, description, version = sys.argv[1:]
with open(marketplace_path) as f:
    m = json.load(f)
plugins = m.setdefault("plugins", [])
existing = next((p for p in plugins if p["name"] == name), None)
if existing:
    existing["source"] = source
    existing["description"] = description
    existing["version"] = version
else:
    plugins.append({
        "name": name,
        "source": source,
        "description": description,
        "category": "development-workflows",
        "version": version,
    })
with open(marketplace_path, "w") as f:
    json.dump(m, f, indent=2)
print(f"  marketplace   {'updated' if existing else 'added'} entry: {name}@{version}")
PYEOF
}

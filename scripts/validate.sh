#!/usr/bin/env bash
# scripts/validate.sh
# Deterministic convention linter — mechanical checks only.
# Judgment-level review (prompt clarity, orchestrator behavior) stays with the
# LLM checkers: /agentic-audit and agentic-arch-check-conventions.
#
# Usage:
#   scripts/validate.sh            # full run
#   scripts/validate.sh --staged   # per-file checks limited to staged files
#                                  # (cheap repo-global checks always run)
#
# Output: one line per violation:  FAIL <check-id> <path>: <message>
# Exit:   0 = clean · 1 = violations found · 2 = usage/internal error
#
# Checks:
#   agent-frontmatter  agents have name/description/model/tools
#   agent-name         frontmatter name == filename stem
#   skill-frontmatter  SKILL.md has name/description; procedures user-invocable: false
#   skill-name         frontmatter name == skill dir name
#   skill-md-present   every dir under skills/{orchestrators,procedures}/ has SKILL.md
#   refs-resolve       frontmatter agents:/related_skills: lists resolve to files
#   agent-collision    no duplicate agent basenames / skill names within a plugin
#   build-config       build.config.json parses; name/description set; globs match
#   marketplace-sync   marketplace entries match build configs and VERSION
#   version-sync       VERSION == every dist plugin.json version
#   docs-links         relative markdown links resolve (living docs only;
#                      historical logs under docs/{evaluation,initiatives,
#                      perf-report,observations,decks} are exempt snapshots)

set -uo pipefail

# Byte-order collation for every `find | sort` below — output must not depend
# on the operator's locale (C vs en_US.UTF-8 sort differently).
export LC_ALL=C

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

usage() { sed -n '2,27p' "$0" | sed 's/^# \{0,1\}//'; }

STAGED=0
for arg in "$@"; do
  case "$arg" in
    --staged)  STAGED=1 ;;
    --help|-h) usage; exit 0 ;;
    *)         echo "Error: unknown argument '$arg'" >&2; usage >&2; exit 2 ;;
  esac
done

violations=0
checked=0

fail() { # check-id path message
  echo "FAIL $1 $2: $3"
  violations=$((violations + 1))
}

STAGED_LIST=""
if [ "$STAGED" -eq 1 ]; then
  STAGED_LIST="$(git diff --cached --name-only --diff-filter=ACMR)"
fi

in_scope() { # path — per-file checks only run on staged files in --staged mode
  [ "$STAGED" -eq 0 ] && return 0
  printf '%s\n' "$STAGED_LIST" | grep -qxF "$1"
}

frontmatter() { awk '/^---[ ]*$/{n++; next} n==1{print} n>=2{exit}' "$1"; }

fm_value() { # file key
  frontmatter "$1" | sed -n "s/^$2:[[:space:]]*//p" | head -1
}

fm_list() { # file key — items of a YAML "- item" list under the key
  frontmatter "$1" | awk -v key="$2" '
    index($0, key ":") == 1 { inlist = 1; next }
    inlist && /^[ ]+-[ ]/   { sub(/^[ ]+-[ ]+/, ""); print; next }
    inlist                  { exit }
  '
}

# ── Per-file: agents ──────────────────────────────────────────────────────────

list_agent_files() {
  { find . -path './cipherpol-*/lib/*/agents/*.md' -type f
    find ./.claude/agents -maxdepth 1 -name '*.md' -type f
  } 2>/dev/null | sed 's|^\./||' | grep -v '/README\.md$' | sort
}

while IFS= read -r f; do
  [ -n "$f" ] || continue
  in_scope "$f" || continue
  checked=$((checked + 1))
  fm="$(frontmatter "$f")"
  for key in name description model tools; do
    printf '%s\n' "$fm" | grep -q "^$key:" \
      || fail agent-frontmatter "$f" "missing frontmatter key '$key'"
  done
  stem="$(basename "$f" .md)"
  nameval="$(printf '%s\n' "$fm" | sed -n 's/^name:[[:space:]]*//p' | head -1)"
  if [ -n "$nameval" ] && [ "$nameval" != "$stem" ]; then
    fail agent-name "$f" "frontmatter name '$nameval' != filename stem '$stem'"
  fi
done < <(list_agent_files)

# ── Per-file: skills ──────────────────────────────────────────────────────────

list_skill_files() {
  { find . -path './cipherpol-*/lib/*/skills/*' -name 'SKILL.md' -type f
    find ./.claude/skills -mindepth 2 -maxdepth 2 -name 'SKILL.md' -type f
  } 2>/dev/null | sed 's|^\./||' | sort
}

while IFS= read -r f; do
  [ -n "$f" ] || continue
  in_scope "$f" || continue
  checked=$((checked + 1))
  fm="$(frontmatter "$f")"
  for key in name description; do
    printf '%s\n' "$fm" | grep -q "^$key:" \
      || fail skill-frontmatter "$f" "missing frontmatter key '$key'"
  done
  case "$f" in
    */skills/procedures/*)
      printf '%s\n' "$fm" | grep -q '^user-invocable: false' \
        || fail skill-frontmatter "$f" "procedure skill must set 'user-invocable: false'"
      ;;
  esac
  dirname_="$(basename "$(dirname "$f")")"
  nameval="$(printf '%s\n' "$fm" | sed -n 's/^name:[[:space:]]*//p' | head -1)"
  if [ -n "$nameval" ] && [ "$nameval" != "$dirname_" ]; then
    fail skill-name "$f" "frontmatter name '$nameval' != skill dir '$dirname_'"
  fi
done < <(list_skill_files)

# ── Global: every skill dir has a SKILL.md (direct children only) ─────────────

while IFS= read -r group; do
  while IFS= read -r d; do
    d="${d#./}"
    [ -f "$d/SKILL.md" ] || fail skill-md-present "$d" "skill directory has no SKILL.md"
  done < <(find "$group" -mindepth 1 -maxdepth 1 -type d | sort)
done < <(find . -type d \( -name orchestrators -o -name procedures \) \
           -path './cipherpol-*/lib/*/skills/*' | sort)

# ── Global: frontmatter agents:/related_skills: references resolve ────────────

resolve_agent() { # scope(item internal|lib) name
  if [ "$1" = "internal" ]; then
    [ -f ".claude/agents/$2.md" ]
  else
    ls cipherpol-*/lib/*/agents/"$2".md >/dev/null 2>&1
  fi
}

resolve_skill() { # scope name
  if [ "$1" = "internal" ]; then
    [ -f ".claude/skills/$2/SKILL.md" ]
  else
    ls cipherpol-*/lib/*/skills/*/"$2"/SKILL.md >/dev/null 2>&1
  fi
}

while IFS= read -r f; do
  [ -n "$f" ] || continue
  case "$f" in .claude/*) scope=internal ;; *) scope=lib ;; esac
  while IFS= read -r ref; do
    [ -n "$ref" ] || continue
    resolve_agent "$scope" "$ref" \
      || fail refs-resolve "$f" "agents: '$ref' does not resolve to an agent file"
  done < <(fm_list "$f" agents)
  while IFS= read -r ref; do
    [ -n "$ref" ] || continue
    resolve_skill "$scope" "$ref" \
      || fail refs-resolve "$f" "related_skills: '$ref' does not resolve to a SKILL.md"
  done < <(fm_list "$f" related_skills)
done < <({ list_agent_files; list_skill_files; })

# ── Global: JSON + collision + link checks (python3, single pass) ─────────────

py_out="$(python3 - <<'PYEOF'
import glob, json, os, re

fails = []
def fail(check, path, msg):
    fails.append(f"FAIL {check} {path}: {msg}")

# Each logical sub-check below is wrapped in its own try/except so one broken
# input (unreadable file, unexpected shape, etc) only voids that sub-checks
# own findings instead of discarding every violation found so far in this
# python pass (entries below tagged "internal" mark such a crash).

# version
version = "0.0.0"
try:
    version = open("VERSION").read().strip()
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        fail("version-sync", "VERSION", f"not plain semver: '{version}'")
except Exception as e:
    fails.append(f"FAIL internal VERSION: version check crashed: {e}")

# build-config + per-plugin collisions
configs = {}
for config_path in sorted(glob.glob("cipherpol-*/plugin/build.config.json")):
    try:
        cfg = json.load(open(config_path))
    except Exception as e:
        fail("build-config", config_path, f"unparseable JSON: {e}")
        continue
    try:
        for key in ("name", "description"):
            if not cfg.get(key):
                fail("build-config", config_path, f"'{key}' missing or empty")
        if cfg.get("name"):
            configs[cfg["name"]] = (config_path, cfg)
        include = cfg.get("include", {})
        for kind in sorted(include):
            for pat in include[kind]:
                if not [d for d in glob.glob(pat) if os.path.isdir(d)]:
                    fail("build-config", config_path,
                         f"include.{kind} pattern '{pat}' matches no directories")
        seen = {}
        for pat in include.get("agents", []):
            for d in sorted(glob.glob(pat)):
                if not os.path.isdir(d):
                    continue
                for dirpath, dirs, files in sorted(os.walk(d)):
                    dirs.sort()
                    for fn in sorted(files):
                        if not fn.endswith(".md"):
                            continue
                        src = os.path.join(dirpath, fn)
                        if fn in seen:
                            fail("agent-collision", src,
                                 f"duplicate agent basename '{fn}' (also {seen[fn]}) — build flattens by basename")
                        else:
                            seen[fn] = src
        seen_skills = {}
        for pat in include.get("skills", []):
            for d in sorted(glob.glob(pat)):
                if not os.path.isdir(d) or not os.path.isfile(os.path.join(d, "SKILL.md")):
                    continue
                name = os.path.basename(d.rstrip("/"))
                if name in seen_skills:
                    fail("agent-collision", d,
                         f"duplicate skill name '{name}' (also {seen_skills[name]})")
                else:
                    seen_skills[name] = d
    except Exception as e:
        fails.append(f"FAIL internal {config_path}: build-config check crashed: {e}")

# marketplace-sync
mp_path = ".claude-plugin/marketplace.json"
try:
    mp = json.load(open(mp_path))
except Exception as e:
    fail("marketplace-sync", mp_path, f"unparseable JSON: {e}")
    mp = {}
for entry in mp.get("plugins", []):
    try:
        name = entry.get("name", "?")
        if name in configs:
            cpath, cfg = configs[name]
            if entry.get("description") != cfg.get("description"):
                fail("marketplace-sync", mp_path,
                     f"{name}: description differs from {cpath} (run scripts/build-plugin.sh)")
        if entry.get("version") != version:
            fail("marketplace-sync", mp_path,
                 f"{name}: version {entry.get('version')} != VERSION {version} (run scripts/build-plugin.sh)")
        src = entry.get("source", "")
        if src.startswith("./") and not os.path.isdir(src):
            fail("marketplace-sync", mp_path,
                 f"{name}: source '{src}' does not exist (run scripts/build-plugin.sh)")
    except Exception as e:
        fails.append(f"FAIL internal {mp_path}: marketplace-sync check crashed for entry {entry!r}: {e}")

# version-sync
for pj in sorted(glob.glob("dist/plugins/*/.claude-plugin/plugin.json")):
    try:
        v = json.load(open(pj)).get("version")
        if v != version:
            fail("version-sync", pj, f"version {v} != VERSION {version} (run scripts/build-plugin.sh)")
    except Exception as e:
        fail("version-sync", pj, f"unparseable JSON: {e}")

# docs-links — living docs only
living = [p for p in ("README.md", "CLAUDE.md", "CONTRIBUTING.md",
                      "docs/README.md", ".claude/agents/README.md") if os.path.isfile(p)]
living += sorted(glob.glob("docs/principles/**/*.md", recursive=True))
link_re = re.compile(r"\[[^\]]*\]\(([^)\s]+)\)")
for doc in living:
    try:
        text = open(doc, encoding="utf-8").read()
        text = re.sub(r"```.*?```", "", text, flags=re.S)  # ignore code fences
        for m in link_re.finditer(text):
            target = m.group(1)
            if target.startswith(("http://", "https://", "mailto:", "#")):
                continue
            path = target.split("#", 1)[0]
            if not path:
                continue
            resolved = os.path.normpath(os.path.join(os.path.dirname(doc), path))
            if not os.path.exists(resolved):
                fail("docs-links", doc, f"broken link '{target}'")
    except Exception as e:
        fails.append(f"FAIL internal {doc}: docs-links check crashed: {e}")

print("\n".join(fails))
PYEOF
)" || { echo "Error: internal python check crashed" >&2; exit 2; }

if [ -n "$py_out" ]; then
  printf '%s\n' "$py_out"
  violations=$((violations + $(printf '%s\n' "$py_out" | grep -c '^FAIL')))
fi

# ── Summary ───────────────────────────────────────────────────────────────────

if [ "$violations" -gt 0 ]; then
  echo "validate: $violations violation(s)"
  exit 1
fi
echo "validate: OK ($checked markdown files + repo-global checks)"

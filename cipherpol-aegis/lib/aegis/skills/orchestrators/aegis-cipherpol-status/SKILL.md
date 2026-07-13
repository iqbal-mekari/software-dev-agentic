---
name: aegis-cipherpol-status
description: Full CipherPol health check — shows platform, project, plugin versions, KMS connectivity, and knowledge coverage for the current project. Runtime/connectivity checks only — for install-level problems (missing settings.json entries, marketplace config, CLAUDE.md markers), use /aegis-installer-doctor.
user-invocable: true
disable-model-invocation: true
allowed-tools: Bash, mcp__cp8__kms_info, mcp__cp8__kms_list, mcp__cp8__kms_fetch
---

Run every step in order. Collect all results, then print a single combined report.

This checks live runtime connectivity — it does not audit install-level config (`settings.json`, marketplace registration, CLAUDE.md markers). For that, run `/aegis-installer-doctor`.

## Step 1 — Resolve context

```bash
echo "$CIPHERPOL_PLATFORM"
echo "$CIPHERPOL_PROJECT"
echo "$CIPHERPOL_THINKER_MODEL"
```

Also grep CLAUDE.md for the managed section:

```bash
grep -E "^\*\*(Platform|Project):\*\*" CLAUDE.md 2>/dev/null
```

CLAUDE.md's `**Platform:**` value is a registry `id` (e.g. `ios-swift`), not a `kms_id` — map it through `cipherpol.json` (`id` → `kms_id`) before using or comparing it, exactly as `aegis-detect-platform` Step 2 does.

Determine:
- `PLATFORM` — from `$CIPHERPOL_PLATFORM` (already a kms_id); fallback to CLAUDE.md `**Platform:**` mapped to kms_id via cipherpol.json; final fallback to codebase markers (run the `aegis-detect-platform` procedure, step 3)
- `PROJECT` — from `$CIPHERPOL_PROJECT`; fallback to CLAUDE.md `**Project:**`; fallback to `basename $(pwd)`
- `THINKER_MODEL` — from `$CIPHERPOL_THINKER_MODEL`; if unset or any value other than `cost-saving`, treat as `optimized` (default)

Cross-check: if `$CIPHERPOL_PLATFORM` and CLAUDE.md `**Platform:**` (mapped to kms_id) both exist but disagree — flag `⚠ conflict`. ios-swift vs. ios is NOT a conflict (same kms_id); only a disagreement after mapping counts.
Same for project.

## Step 2 — Plugin versions

```bash
claude plugin list 2>/dev/null | grep cipherpol || true
```

Check for `cipherpol-aegis` and `cipherpol-8` in the output. Note versions.

Also detect cp8 registration and the latest cached version on disk:

```bash
# cp8 registration: project scope first (.mcp.json), then user scope (~/.claude.json)
cat .mcp.json 2>/dev/null | python3 -c "import sys,json; d=json.load(sys.stdin); print('registered' if 'cp8' in d.get('mcpServers',{}) else '')" 2>/dev/null || true
cat ~/.claude.json 2>/dev/null | python3 -c "import sys,json; d=json.load(sys.stdin); print('registered' if 'cp8' in d.get('mcpServers',{}) else '')" 2>/dev/null || true
# Latest cached version on disk — the launcher re-resolves this at every session start
ls ~/.claude/plugins/cache/cipherpol/cipherpol-8/ 2>/dev/null | sort -t. -k1,1n -k2,2n -k3,3n | tail -1
```

The `cp8` launcher is version-agnostic (`args` is shell text — `latest=$(ls ... | tail -1) && exec bash .../$latest/kms/server.sh` — no literal version is stored). There is no way to read back which version an already-running session resolved to, so don't report an "active version"; only report the latest version on disk. If neither file has `mcpServers.cp8`, flag `✗ not registered`.

## Step 3 — KMS connectivity

Call `kms_info()`. If the tool is unavailable or the call fails → KMS is OFFLINE.

If ONLINE:
- Call `kms_list()` with no filters → full TOC
- Group by `platform` → `project` → sum node counts
- Note distinct topics per row

## Step 4 — Scoped load probe

Using resolved `PLATFORM` and `PROJECT`:

```
kms_list(platform="{PLATFORM}", discipline="engineering")
kms_list(platform="{PLATFORM}", project="{PROJECT}", discipline="engineering")
```

Report node counts and topic lists for each call.

## Step 5 — Project knowledge snapshot

Take the first two topics from the project-scoped engineering probe (Step 4) that have meaningful content.
Skip any topic whose first pattern body is under 100 characters — those are file-header stub nodes produced by the `##`-chunking strategy (the actual content lives in child nodes like `account`, `auth`, `attendance`, etc.).
For each qualifying topic:
1. `kms_list(platform, project, discipline="engineering", topic=<topic>)` — get available patterns for that topic.
2. `kms_fetch(platform, project, discipline="engineering", topic=<topic>, pattern=<first pattern from list>)` — extract a 2–3 line excerpt.

## Report

Print one combined report. Do not add text beyond the blocks below.

```
CipherPol Status
══════════════════════════════════════════════════════

Context
───────────────────────────────────────────────────────
Platform       {PLATFORM} (kms_id)   source: {env | CLAUDE.md | detected (markers)}
Project        {PROJECT}              source: {env | CLAUDE.md | dirname}
Thinker model  {THINKER_MODEL}        (opus planners/strategists | sonnet if cost-saving)
⚠ conflict: CIPHERPOL_PLATFORM=android but CLAUDE.md says ios-swift (kms_id: ios)  ← only if mismatch

Plugins
───────────────────────────────────────────────────────
cipherpol-aegis   {version | ✗ not installed}
cipherpol-8    {version | ✗ not installed}
  MCP server  launcher resolves latest at start (version-agnostic); latest on disk: {latest-version}

KMS: {ONLINE | OFFLINE}
───────────────────────────────────────────────────────
Total nodes: {N}

platform   project       nodes   topics
──────────────────────────────────────────────────────
flutter    (base)        {N}     standard_architecture, use_case, ...
flutter    talenta       {N}     api_endpoints, feature_inventory, ...
...

Load probe — platform: {PLATFORM}  project: {PROJECT}
──────────────────────────────────────────────────────
platform base    {N nodes}   topics: {list}
project scoped   {N nodes}   topics: {list | ⚠ 0 nodes — run /kms-seed}

Project snapshot — {PROJECT}
──────────────────────────────────────────────────────
{topic_1}   {2–3 line excerpt | ⚠ empty body}
{topic_2}   {2–3 line excerpt | ⚠ empty body}
```

**Flags:**
- `⚠ conflict` — env var and CLAUDE.md (mapped to kms_id) disagree; env var takes precedence
- `⚠ not installed` — plugin missing; run `install-plugin.sh`
- `⚠ 0 nodes` on project-scoped probe — run `/kms-seed`
- `⚠ empty body` — node has content under 100 chars after skipping header stubs; may need `/kms-seed` to populate

**KMS OFFLINE block:**
```
KMS: OFFLINE
  kms_info tool unavailable. Ensure mcpServers.cp8 is configured in .mcp.json (project) or ~/.claude.json (user) and restart Claude Code.
```

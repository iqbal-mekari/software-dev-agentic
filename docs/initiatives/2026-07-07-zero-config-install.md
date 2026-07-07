# Zero-Config Downstream Install Initiative

**Status:** In Progress
**Date:** 2026-07-07
**Author:** Iqbal
**Related:** [2026-07-07-deterministic-contributor-ops.md](2026-07-07-deterministic-contributor-ops.md) · [../principles/repo-structure.md](../principles/repo-structure.md) · [../../README.md](../../README.md)

**Goal:** `scripts/install-plugin.sh`, run bare inside a downstream project, just works — platform auto-detected from codebase markers, config written to the team-shared `.claude/settings.json` — so the per-repo footprint of adopting CipherPol drops to a name tag, and the second engineer on a project needs zero setup beyond trusting the repo.

---

## Why

- **Split-brain settings.** The installer wrote `env.CIPHERPOL_PLATFORM/PROJECT` + `skillListingBudgetFraction` to personal, gitignore-recommended `.claude/settings.local.json`, while `claude plugin install --scope project` writes `enabledPlugins` to the committed `.claude/settings.json`. Teammates never inherited the env config, and `/aegis-installer-doctor` step 3 already grepped `settings.json` — warning on perfectly correct installs.
- **`--platform` was mandatory friction.** `cipherpol.json` already carries `detection_markers` per platform, and the `aegis-detect-platform` skill already falls back to codebase markers at runtime. Only the installer ignored them.
- **Found drifts fixed en route:** `/aegis-cipherpol-status` read the MCP registration from the wrong file and key (`~/.claude/settings.json → mcpServers.kms`; reality is `cp8` in project `.mcp.json` or user `~/.claude.json`); `developer-fetch-figma` read the raw env var instead of the detect-platform procedure; README documented platform *ids* as env values where the installer actually writes *kms_ids*.

## Decisions Locked

- Shared `.claude/settings.json` is the **default** target (platform/project are project facts, not personal preferences); `--local` writes to `.claude/settings.local.json` for personal overrides. The installer's `.gitignore` patch now also ignores `settings.local.json`.
- Detection reads `detection_markers` from `cipherpol.json` — single source of truth, no marker copy in bash. Precedence = registry order (flutter first; Flutter repos contain android/ios subprojects). Root-level, non-recursive matching. Multi-match is loud (lists the losers + override hint); zero-match exits 1 with the full marker table.
- Strict args per repo standard: unknown flag → usage + exit 2. New `--dry-run` prints planned actions and touches nothing.
- Stacked on the deterministic-contributor-ops branch (PR #1) — this work edits files that PR rewrote.

## Phases

- [ ] **Phase 0 — Branch + this doc**
- [ ] **Phase 1 — Installer rewrite:** strict args, marker auto-detection, shared-settings default + `--local`, `.gitignore` settings.local.json entry, `--dry-run`.
- [ ] **Phase 2 — Skill fixes:** cipherpol-status cp8 probe + `detected (markers)` source label; fetch-figma routes through `aegis-detect-platform`; detect-platform source-of-truth note; installer-doctor local-fallback note + gitignore check.
- [ ] **Phase 3 — Docs alignment:** README (shared default, optional `--platform`, kms_id env values), repo-structure installer section, CLAUDE.md example.
- [ ] **Phase 4 — Rebuild cipherpol-aegis + validate.**
- [ ] **Phase 5 — Fixture verification + stacked PR.**

## Verification

_Results table filled at completion._

## Follow-ups (out of scope)

- Consolidate the duplicated detection tables in `.claude/agents/kms-*-worker.md` onto `cipherpol.json` `detection_markers`.
- Optional `cipherpol-9` install support in the installer.

---

## Changelog

See git history for this file.

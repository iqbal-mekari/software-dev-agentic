# Deterministic Contributor Ops Initiative

**Status:** Done
**Date:** 2026-07-07
**Author:** Iqbal
**Related:** [../principles/repo-structure.md](../principles/repo-structure.md) · [../../CONTRIBUTING.md](../../CONTRIBUTING.md)

**Goal:** Contributors onboard easily, and every repo operation is deterministic — same input → same output, failures loud, never silent.

---

## Why

The contributor experience drifted badly from reality:

- Governing docs (`repo-structure.md`, `agentic-directory-structure.md`, `README.md`, `.claude/agents/README.md`) described a defunct `lib/core/` + `packages/*.pkg` + `setup-symlinks.sh` layout. The actual tree is `cipherpol-aegis/lib/{aegis,developer,qa}/`.
- The documented first contributor step invoked `developer-issue-worker` — an agent that does not exist.
- `CLAUDE.md` taught `build-plugin.sh --platform=flutter-mobile-talenta`: the script only parses `--target=` (unknown flags silently ignored → builds *everything*), and that platform id is invalid.
- No CONTRIBUTING.md, no lint, no CI, no installed hooks. All validation was LLM-judgment via slash commands.
- The build had silent failure modes: empty include-glob → empty plugin with exit 0; malformed `build.config.json` → empty `$NAME` → `rm -rf dist/plugins/` wipes all built plugins; agent basename collisions silently overwrite; skill name collisions silently drop; marketplace descriptions never refresh (live drift confirmed).

## Decisions Locked

- Full sweep on one branch (`chore/deterministic-contributor-ops`), one PR.
- Enforcement is **local only**: `scripts/validate.sh` + pre-commit hook via `scripts/setup-hooks.sh`. No GitHub Actions.
- The `developer-issue-worker` instruction is **removed**, replaced by a plain branch + `gh issue` workflow.
- Mechanical checks live in `validate.sh`; judgment checks (prompt clarity, orchestrators-never-write) stay with the LLM checkers (`/agentic-audit`, `agentic-arch-check-conventions`).
- `CONTRIBUTING.md` is the single required-reading entry point; design-principles + conventions become reference-before-designing.

## Phases

- [x] **Phase 0 — Branch + this plan doc**
- [x] **Phase 1 — Script hardening:** strict args in `build-plugin.sh` (`--target`/`--list`/`--help`, exit 2 on unknown incl. `--platform`); no `git add` side effect; `plugin-lib.sh` loud failures (required config fields, collision hard-errors naming both sources, zero-match/zero-copy errors, marketplace description refresh, author from marketplace `owner`); `rm -rf` guards in all three `*/plugin/build.sh`.
- [x] **Phase 2 — Deterministic validation:** `scripts/validate.sh` (check-ids: agent-frontmatter, agent-name, skill-frontmatter, skill-name, skill-md-present, agents-resolve, agent-collision, build-config, marketplace-sync, version-sync, docs-links; `--staged` mode; exit 0/1/2) + `scripts/setup-hooks.sh` + pre-commit hook runs `validate.sh --staged`.
- [x] **Phase 3 — Docs sweep:** new `CONTRIBUTING.md`; slim `CLAUDE.md`; fix/rewrite stale docs (`repo-structure.md`, `agentic-directory-structure.md`, conventions/design-principles/glossary path fixes, `README.md`, `docs/README.md`, evaluation index, `.claude/agents/README.md`, scaffold-worker persona step, arch-check-conventions); repair `release` + `build-plugins` skills (validate gate, origin-only push, drop always-stale KMS freshness prompt, correct build flag).
- [x] **Phase 4 — Rebuild + reconcile:** full build exercises the guards; marketplace description drift fixed; full `validate.sh` pass; hooks installed.
- [x] **Phase 5 — Verification:** run the test table below, flip Status to Done, push, PR.

## Verification

| Test | Expected |
|---|---|
| `validate.sh` on clean tree | exit 0 |
| Remove `model:` from one agent (temp) | exit 1, `FAIL agent-frontmatter` naming the file |
| Duplicate agent basename across personas (temp) | validate FAIL + build hard-errors naming both sources |
| `build-plugin.sh --platform=flutter` | exit 2, points at `--target` |
| `--bogus` / `--help` / `--list` | exit 2 usage / usage text / 3 plugin names |
| Blank `"name"` in a build.config.json (temp) | exit 1 **before** any `rm -rf`; dist intact |
| Build twice consecutively | second build → zero git diff |
| Commit staged violation after setup-hooks | blocked; `--no-verify` bypasses |
| Stage reference `.md` edit + commit | ref-count updater still fires |
| Grep sweep for `lib/core`, `setup-symlinks`, `ai-platforms`, `--platform=all`, `developer-issue-worker` in README/CLAUDE/CONTRIBUTING/docs/.claude | zero hits (historical eval/initiative logs exempt) |

## Results

All verification tests passed on 2026-07-07:

| Test | Result |
|---|---|
| `validate.sh` clean tree | ✅ exit 0 — `validate: OK (127 markdown files + repo-global checks)` |
| Missing `model:` key (injected) | ✅ exit 1, `FAIL agent-frontmatter` naming the file |
| Duplicate agent basename (injected) | ✅ validate `FAIL agent-collision` + build exit 1 naming both sources |
| `build-plugin.sh --platform=flutter` | ✅ exit 2, redirects to `--target` / install-plugin.sh |
| `--bogus` / `--help` / `--list` | ✅ exit 2 + usage / usage text / 3 plugin names |
| Blank `"name"` in build.config.json (injected) | ✅ exit 1 before any `rm -rf`; `dist/` intact (both orchestrator and module paths) |
| Consecutive rebuilds | ✅ zero git diff (deterministic) |
| Commit with staged violation | ✅ blocked by pre-commit; `--no-verify` bypasses |
| Staged reference-doc edit | ✅ ref-count updater fires (`<!-- N -->` refreshed) |
| Stale-reference grep sweep | ✅ zero hits (sole exemption: `agentic-generate-platform-worker.md`, flagged follow-up) |

Bonus finding: the committed `dist/` was already stale before this initiative — the QA
Patrol persona (merge 262de49) had never been rebuilt into the shipped artifact. The
Phase 4 rebuild reconciled it; the new marketplace-sync/version-sync checks prevent a
recurrence.

Follow-ups (out of scope, flagged):
- `agentic-generate-platform-worker.md` targets a removed `ai-platforms/` output tier — needs a redesign session.
- `scripts/install-plugin.sh` does not install `cipherpol-9` (documented as such).

---

## Changelog

See git history for this file.

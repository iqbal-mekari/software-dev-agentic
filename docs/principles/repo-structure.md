> Author: Puras Handharmahua · 2026-04-09
> Related: [agentic-design-principles.md](agentic/agentic-design-principles.md)

## Delivery Mechanism

Distribution: **Claude Code Plugin** — three plugins ship from this repo.

| Plugin | Contains | Installed by |
|---|---|---|
| `cipherpol-aegis` | Agents + skills (all personas) | `install-plugin.sh --platform=<id>` |
| `cipherpol-8` | KMS MCP server (ChromaDB + knowledge) | `install-plugin.sh --platform=<id>` |
| `cipherpol-9` | Generic plan-then-build orchestration (agent-agnostic) | `claude plugin install cipherpol-9@cipherpol` (not covered by `install-plugin.sh`) |

Each plugin is built from its own `<module>/plugin/build.sh` (e.g. `cipherpol-aegis/plugin/build.sh`, `cipherpol-8-kms/plugin/build.sh`, `cipherpol-9/plugin/build.sh`) via `scripts/build-plugin.sh`, and published to the marketplace at `hndhr/software-dev-agentic`. Platform and project IDs are defined in `cipherpol.json`.

`software-dev-agentic` is the single source of truth — agents, skills, and knowledge ship to downstream projects via the installed plugins. For the agent design principles that govern what goes into these files, see [agentic-design-principles.md](agentic/agentic-design-principles.md).

---

## Repository Structure

```
software-dev-agentic/
  cipherpol-aegis/            ← agents + skills plugin module (all personas)
    lib/
      aegis/                  ← cross-cutting/utility persona
        skills/
          orchestrators/<name>/SKILL.md
          procedures/<name>/SKILL.md
        reference/
      developer/              ← developer persona
        agents/
        skills/
          orchestrators/<name>/SKILL.md
          procedures/<name>/SKILL.md
        reference/
      qa/                     ← qa persona
        agents/
        skills/
          orchestrators/<name>/SKILL.md
          procedures/<name>/SKILL.md
        reference/
    plugin/
      build.sh                ← assembles agents + skills from cipherpol-aegis/lib/
      build.config.json
  cipherpol-8-kms/            ← KMS plugin module
    knowledge-sources/        ← raw knowledge docs (_inbox/ + universal/ + platform/ + projects/)
    domain/                   ← KMS domain layer (sources, use_cases)
    data/                     ← ChromaDB repository implementation
    application/              ← MCP server (kms_list, kms_fetch, kms_query, kms_upsert)
    dashboard/                ← KMS dashboard
    eval/                     ← evaluation harness
    docs/                     ← KMS-internal docs (incl. kms-knowledge-source-rules.md)
    scripts/
    db/                       ← local ChromaDB store (not committed)
    sources.yaml              ← registered knowledge sources
    plugin/
      build.sh                ← assembles KMS server + ChromaDB from cipherpol-8-kms/
      build.config.json
  cipherpol-9/                ← generic plan-then-build orchestration module
    lib/
      cp9/
        agents/
        skills/
          orchestrators/<name>/SKILL.md
        reference/
    plugin/
      build.sh                ← assembles agents + skills from cipherpol-9/lib/
      build.config.json
  .claude/                    ← this repo's own internal tooling
    agents/                   ← internal tooling agents (NOT bundled)
    skills/                   ← internal tooling skills (NOT bundled)
  scripts/
    build-plugin.sh     ← builds one/all plugins (discovers via */plugin/build.sh)
    install-plugin.sh   ← installs a built plugin into a downstream project
    validate.sh         ← deterministic convention linter
    setup-hooks.sh      ← installs validate.sh as a pre-commit hook
    plugin-lib.sh       ← shared shell helpers
  .claude-plugin/
    marketplace.json    ← marketplace manifest listing all three plugins
  cipherpol.json        ← platform + project registry
  dist/plugins/         ← built plugin output (committed)
  CONTRIBUTING.md        ← contributor entry point
  VERSION                ← current release version
```

**`lib/` boundary:** There is no single top-level `lib/`. Each plugin module owns its own `lib/` (`cipherpol-aegis/lib/`, `cipherpol-9/lib/`) or equivalent source tree (`cipherpol-8-kms/`), which bundles into that module's plugin and ships downstream. Everything outside a module's source tree (`scripts/`, `.claude/`, `dist/`, root config files) is build/repo tooling — never bundled.

**`.claude/` boundary:** `.claude/agents/` and `.claude/skills/` are internal tooling for maintaining this repo. They are NOT bundled into downstream plugins.

---

## Key Design Decisions

### 1. All Agents and Skills in `cipherpol-aegis/lib/`

**Decision:** Agents and skills are organized persona-first, three personas in total: `developer`, `qa`, and the cross-cutting `aegis` persona. Each persona owns a subdirectory at `cipherpol-aegis/lib/<persona>/` containing its `skills/{orchestrators,procedures}/`, and optionally `agents/` and `reference/`. Cross-cutting agents and skills (kaku, lucci, cipherpol-status, etc.) live in `cipherpol-aegis/lib/aegis/`. All are platform-agnostic — they contain no platform-specific paths, syntax, or framework references.

Platform awareness is handled at runtime via two mechanisms:
- **KMS** — agents load platform-specific conventions via `kms_list` → `kms_query` scoped to the current platform
- **Runtime platform param** — the calling skill passes `platform` explicitly in every worker spawn prompt

There is no `lib/platforms/` directory. All agents and skills ship to all platform installs via the same `cipherpol-aegis` plugin.

> For the platform-agnosticism rule, see [agentic-design-principles.md — P2](agentic/agentic-design-principles.md#2-agents--brain-decision-maker).

---

### 2. Three-Plugin Split — Agents vs Knowledge vs Generic Orchestration

**Decision:** `cipherpol-aegis`, `cipherpol-8`, and `cipherpol-9` are separate plugins with separate installation and update cycles.

| Plugin | What it is | When to rebuild |
|---|---|---|
| `cipherpol-aegis` | Agents + skills (persona-specific) | New agent, skill, or persona |
| `cipherpol-8` | KMS server + ChromaDB | New knowledge source or KMS code change |
| `cipherpol-9` | Generic plan-then-build orchestration (persona-agnostic) | New `cp9` agent or orchestration skill change |

**Rationale:** Knowledge updates (seeding new docs into ChromaDB) should not require rebuilding the agents plugin, and generic task orchestration evolves independently of persona-specific work. All three plugins are independently versioned and can be updated separately.

`cipherpol-8` bundles the full KMS Python package and a pre-seeded ChromaDB database. The MCP server starts on demand — no manual server management.

---

### 3. KMS as the Knowledge Layer

**Decision:** Implementation patterns, architectural conventions, and SDLC knowledge live in `cipherpol-8-kms/knowledge-sources/` and are retrieved by agents via MCP tools — not by grepping flat reference files.

Three tiers in `cipherpol-8-kms/knowledge-sources/`:

```
universal/              → general principles (SOLID, Clean Architecture, SDLC-wide)
  └─ {discipline}/
       └─ {area}/       → core | design-system
            └─ {artifact}.md
platform/               → platform implementation conventions
  └─ {platform}/        → flutter | ios | android | web
       └─ {discipline}/
            └─ {area}/  → core | design-system
                 └─ {artifact}.md
projects/               → project-specific deviations only
  └─ {project-name}/
       └─ {area}/       → core | design-system
            └─ {artifact}.md
```

Agents always query with explicit `platform` and `project` filters. The cascade resolves `project → platform → universal` — agents always get the most specific matching knowledge.

> For KMS design rationale see [kms-design-principles.md](kms/kms-design-principles.md). For path conventions, metadata schema, and retrieval protocol see [kms-conventions.md](kms/kms-conventions.md). For seeding strategy see [kms-seeding.md](kms/kms-seeding.md).

---

### 4. Persona-First Layout in `cipherpol-aegis/lib/`

**Decision:** Personas are top-level directories under `cipherpol-aegis/lib/`. Each persona owns its own `skills/{orchestrators,procedures}/`, and optionally `agents/` and `reference/` subdirs. Cross-cutting components (kaku-worker, lucci-planner, cipherpol-status, etc.) live in `cipherpol-aegis/lib/aegis/`.

Adding a new persona: Create `cipherpol-aegis/lib/<persona>/agents/` and `cipherpol-aegis/lib/<persona>/skills/{orchestrators,procedures}/`. The `cipherpol-aegis` build uses `cipherpol-aegis/lib/*/agents` and `cipherpol-aegis/lib/*/skills/*/*/` glob patterns — it picks up any new persona automatically with no config change.

---

### 5. `cipherpol.json` — Platform and Project Registry

**Decision:** Platform IDs, KMS IDs, detection markers, and project mappings are defined in a single `cipherpol.json` at the repo root. `install-plugin.sh` reads this file to resolve `--platform` and `--project` args — no hardcoded values in scripts.

```json
{
  "platforms": [
    { "id": "flutter", "kms_id": "flutter", "label": "Flutter / Dart / BLoC", "detection_markers": ["pubspec.yaml"] },
    { "id": "ios-swift", "kms_id": "ios", "label": "iOS / Swift / UIKit" }
  ],
  "projects": [
    { "id": "mobile-talenta", "kms_id": "mobile-talenta", "platform": "flutter" }
  ]
}
```

Adding a new platform or project: add an entry to `cipherpol.json`. No script changes needed.

---

## Convention Compliance System

CipherPol enforces its own conventions through a two-tier review system that audits *agent and skill files in this repo* — there is no downstream code reviewer here (the `auditor` persona was folded into `developer-*` agents).

**Mechanical tier — `scripts/validate.sh`**

A deterministic convention linter, mechanical checks only: `agent-frontmatter`, `agent-name`, `skill-frontmatter`, `skill-name`, `skill-md-present`, `refs-resolve`, `agent-collision`, `build-config`, `marketplace-sync`, `version-sync`, `docs-links`. Run manually (`scripts/validate.sh` or `scripts/validate.sh --staged`), or automatically pre-commit once `scripts/setup-hooks.sh` has installed the git hook. Exit codes: `0` clean, `1` violations found, `2` usage/internal error.

**Judgment tier — LLM checkers**

| Checker | Location | Audits |
|---|---|---|
| `/agentic-audit` → `agentic-arch-review-worker` | `.claude/skills/agentic-audit/`, `.claude/agents/` | Prompt clarity, orchestrator behavior, Search Protocol quality, naming judgment calls |
| `agentic-arch-check-conventions` | `.claude/skills/agentic-arch-check-conventions/` | Structured per-file convention review (frontmatter, Strategists/Workers rules, platform-agnosticism, reference reads, naming) |

> Why separate from `validate.sh`? Judgment calls (is this prompt ambiguous? does this orchestrator behave correctly?) can't be checked deterministically — they stay with LLM checkers, while everything mechanical (frontmatter presence, name-matches-filename, path resolution, marketplace/VERSION sync) runs cheaply and consistently via the script.

**Severity levels (used by the judgment-tier checkers):**
- 🔴 Critical — missing required frontmatter, broken reference path, "Read completely" violation on catalog files, platform-specific content in a `cipherpol-aegis/lib/*/agents/` file
- 🟡 Warning — wrong model, missing Search Protocol/Output, prompt clarity issues
- 🟢 Info — naming deviation, description could be more specific

---

## "What Goes Where"

| Content | Location |
|---|---|
| Persona agents (strategists, planners, workers) | `cipherpol-aegis/lib/<persona>/agents/` |
| Cross-cutting utility agents (kaku, lucci, etc.) | `cipherpol-aegis/lib/aegis/agents/` |
| Internal tooling agents (not shipped) | `.claude/agents/` |
| Persona skills (Type O / Type P) | `cipherpol-aegis/lib/<persona>/skills/{orchestrators,procedures}/<skill-name>/` |
| Cross-cutting skills (cipherpol-status, etc.) | `cipherpol-aegis/lib/aegis/skills/{orchestrators,procedures}/<skill-name>/` |
| Internal tooling skills (not shipped) | `.claude/skills/<skill-name>/` |
| Architecture + SDLC knowledge | `cipherpol-8-kms/knowledge-sources/{universal,platform,projects}/` |
| Generic plan-then-build agents/skills | `cipherpol-9/lib/cp9/{agents,skills/orchestrators}/` |
| Plugin definitions | `<module>/plugin/` (e.g. `cipherpol-aegis/plugin/`, `cipherpol-8-kms/plugin/`, `cipherpol-9/plugin/`) |
| `CLAUDE.md` | downstream project root |
| `settings.json` | downstream `.claude/` |

> Rule of thumb: is it shipped to downstream projects? → the relevant module's `lib/` (or source tree). Is it knowledge agents query at runtime? → `cipherpol-8-kms/knowledge-sources/`. Is it tooling for maintaining this repo only? → `.claude/`.

---

## Setup & Installation

```bash
# One-time: install the pre-commit hook that runs validate.sh
scripts/setup-hooks.sh

# Build all plugins
scripts/build-plugin.sh

# Build a specific plugin
scripts/build-plugin.sh --target=cipherpol-aegis
scripts/build-plugin.sh --target=cipherpol-8
scripts/build-plugin.sh --target=cipherpol-9

# Install into a downstream project (run from the project root)
scripts/install-plugin.sh                                  # auto-detect platform from codebase markers
scripts/install-plugin.sh --platform=ios-swift --project=talenta-ios
scripts/install-plugin.sh --local                          # personal settings.local.json instead of shared
scripts/install-plugin.sh --dry-run                        # preview planned actions, change nothing

# Test a built plugin locally
claude --plugin-dir dist/plugins/cipherpol-aegis
```

**What `install-plugin.sh` does:**
1. Resolves platform (explicit `--platform` or auto-detected from `cipherpol.json` `detection_markers`, registry-order precedence) + project from `cipherpol.json`
2. Adds the marketplace (`hndhr/software-dev-agentic`) and installs `cipherpol-aegis` + `cipherpol-8` at project scope (`enabledPlugins` in `.claude/settings.json`)
3. Writes `env.CIPHERPOL_PLATFORM/PROJECT` + `skillListingBudgetFraction` to the committed `.claude/settings.json` (or `settings.local.json` with `--local`)
4. Syncs the managed section in `CLAUDE.md` with platform and project context
5. Patches `.gitignore` (`.claude/agentic-state/`, `.claude/settings.local.json`)
6. Registers the `cp8` MCP server in the project's `.mcp.json`

**Adopting updates:**
```bash
git pull                                        # pull latest from this repo
scripts/build-plugin.sh                         # rebuild all plugins
scripts/install-plugin.sh --platform=<platform> # reinstall into project
```

---

## Contribution Workflow

See [`CONTRIBUTING.md`](../../CONTRIBUTING.md) at the repo root for the full contributor entry point (quickstart, repo map, validation, build, required reading). In short: branch → edit under `cipherpol-aegis/lib/` (or the relevant module) → `scripts/validate.sh` → PR → merge + `/release`.

---

## Related Links

- [Agentic Coding Assistant — Core Design Principles](https://jurnal.atlassian.net/wiki/spaces/~611df3da650a26006e44928d/pages/51126370416)
- CipherPol repository

---

## Changelog

See git history for this file.

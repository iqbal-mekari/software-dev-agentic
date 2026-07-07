> Author: Puras Handharmahua · 2026-06-13
> Related: [agentic-conventions.md](agentic-conventions.md) · [agentic-design-principles.md](agentic-design-principles.md) · [agentic-glossary.md](agentic-glossary.md) · [../repo-structure.md](../repo-structure.md)

What is where inside `cipherpol-aegis/lib/` and the agentic side of `.claude/` — the map. The agentic side now spans three modules (`cipherpol-aegis/`, `cipherpol-9/`, `cipherpol-8-kms/`), each shipping its own plugin, but persona anatomy specifically lives in `cipherpol-aegis/lib/`. For naming conventions, component types, and authoring rules, see [agentic-conventions.md](agentic-conventions.md).

---

## `cipherpol-aegis/lib/<persona>/` — Persona Anatomy

```
cipherpol-aegis/lib/<persona>/
├── agents/                          → strategists, planners, workers (optional — not every persona has one)
├── skills/
│   ├── orchestrators/
│   │   └── <skill-name>/SKILL.md    → Type O — user-facing entry skills
│   └── procedures/
│       └── <skill-name>/SKILL.md    → Type P — thin, agent-only, create-only skills (may carry a scripts/ subdir)
└── reference/                       → flat, persona-specific reference docs
    ├── <name>-catalog.md            → queryable symbol/component inventory — symbol-query, never read in full
    └── plan-format.md, findings-format.md, layer-contracts.md, etc. → cross-agent schema/contract docs
```

Current personas: `aegis`, `developer`, `qa` — each lives at `cipherpol-aegis/lib/<persona>/`. `developer` and `qa` both have `agents/`, `skills/orchestrators/`, `skills/procedures/`, and `reference/`. `aegis` is the cross-cutting utility persona — it currently has **no `agents/` dir**, all its capability sits in `skills/` (`aegis-cipherpol-status`, `aegis-installer-doctor`, `aegis-detect-platform`, `aegis-kms-load`, `aegis-kms-lookup`, etc.) plus `reference/`. A missing `agents/` is valid, not a gap — see [Component Types — Persona](agentic-conventions.md#persona) for requirements.

---

## `cipherpol-9/lib/cp9/` — Generic Plan-then-Build (Not a Persona)

```
cipherpol-9/lib/cp9/
├── agents/     → cp9-fukurou-planner.md, cp9-jabra-discovery.md, cp9-kaku-worker.md
├── skills/orchestrators/cp9-rob-lucci/SKILL.md   → Type O pairing planner + worker
└── reference/
```

`cipherpol-9` follows the same persona-anatomy convention as `cipherpol-aegis`, but `cp9` is a single generic plan-then-build agent set, not a CipherPol persona — it has no domain scope of its own. See `cipherpol-9`'s own docs for detail; not duplicated here.

---

## `<module>/plugin/` — Plugin Definitions

Each module owns its own `plugin/{build.sh,build.config.json}` — there is no shared plugins tree across modules.

```
cipherpol-aegis/plugin/
├── build.sh              → calls scripts/plugin-lib.sh's copy_agents / copy_skills / copy_reference
└── build.config.json
    { "include": {
        "agents":    ["cipherpol-aegis/lib/*/agents"],
        "skills":    ["cipherpol-aegis/lib/*/skills/*/*/"],
        "reference": ["cipherpol-aegis/lib/*/reference"] } }
```

`cipherpol-9/plugin/build.config.json` has the identical shape, pointed at `cipherpol-9/lib/*/...`. `cipherpol-8-kms/plugin/build.config.json` is different in kind — it packages the KMS Python server + ChromaDB, not agents/skills; see `cipherpol-8-kms/` and `docs/principles/kms/` instead.

**Flattening mechanic (`scripts/plugin-lib.sh`) — read before naming anything:**
- `copy_agents()` copies every matched `agents/*.md` straight to `dist/plugins/<name>/agents/<basename>.md` — **no persona subfolder**. Two personas sharing an agent basename fails the build loudly.
- `copy_skills()` copies each matched leaf `<skill-name>/` dir to `dist/plugins/<name>/skills/<skill-name>/` — **no persona subfolder**, and the `orchestrators`/`procedures` grouping does not survive into the shipped plugin. Same duplicate-name failure mode.
- `copy_reference()` is the exception — it **preserves** a persona subfolder: `dist/plugins/<name>/reference/<persona>/**`.
- Net effect: agent and skill basenames must be unique across the **whole plugin**, not just within one persona — exactly why every name is prefixed with its persona (`developer-*`, `qa-*`, `aegis-*`, `cp9-*`). `scripts/validate.sh`'s `agent-collision` check enforces this same rule mechanically before the build ever runs.

---

## `.claude/` — Internal Tooling (Not Bundled)

```
.claude/
├── agents/*.md    → internal tooling agents (e.g. agentic-arch-review-worker, agentic-migrate-worker, agentic-scaffold-worker, kms-seed-orchestrator, kms-extract-worker)
└── skills/<name>/SKILL.md   → internal tooling skills (e.g. agentic-arch-check-conventions, agentic-audit, agentic-consult, agentic-scaffold, build-plugins, kms-audit, kms-contribute, kms-extract-codebase, kms-seed, release)
```

Not shipped to downstream plugins — see [repo-structure.md — `.claude/` boundary](../repo-structure.md#repository-structure).

---

## Runtime State (Downstream Projects Only)

Not part of this repo. See [agentic-runtime-structure.md](agentic-runtime-structure.md) for what lands on disk in a downstream project when a persona runs (`.claude/agentic-state/`, run directories, `state.json`, etc.).

---

## Changelog

See git history for this file.

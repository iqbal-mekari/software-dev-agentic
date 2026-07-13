# CipherPol

> Claude Code toolkit for Clean Architecture projects

A multi-platform agentic toolkit — agents, skills, and architecture knowledge for Clean Architecture projects. Distributed as **Claude Code plugins**.

**Platforms:** Flutter · iOS (Swift/UIKit) · Android (Kotlin) · Web (Next.js)

---

## How it works

Agents are organized into **personas** — coherent workflow groups (developer, qa, aegis). All three ship in a single `cipherpol-aegis` plugin. The former standalone debugger and tracker personas are now folded into developer: debugging lives in `developer-debug-*` agents, and ticket/Jira lifecycle lives in `developer-jira-ticket-*` / `developer-adjust-ticket-*` agents.

Platform-specific knowledge lives in the **KMS** (ChromaDB-backed MCP server, `cipherpol-8`). Agents query `kms_list` → `kms_query` at runtime, scoped to the project's platform. Project-specific context (feature inventory, deviations, API endpoints) is seeded per project via the `kms_upsert` MCP tool (see [Setup, step 5](#5-seed-project-knowledge)).

Platform is declared once in the project's committed `.claude/settings.json` (`CIPHERPOL_PLATFORM`, written by the installer — use `--local` for a personal, gitignored override in `.claude/settings.local.json`) and cross-checked against `CLAUDE.md`. Agents resolve it automatically — no per-platform plugin needed.

Unfamiliar term? Check the [glossary](docs/principles/glossary.md) — a one-line index of every project-specific term, with pointers to the full module glossary.

---

## Setup

### 1. Register marketplace (once per machine)

**CLI:**
```bash
claude plugin marketplace add hndhr/software-dev-agentic
```

**Manual** — add to `~/.claude/settings.json`:
```json
{
  "extraKnownMarketplaces": {
    "cipherpol": {
      "source": { "source": "github", "repo": "hndhr/software-dev-agentic" }
    }
  }
}
```

> **Migrating from `sda`?** Remove the old `sda` entry from `extraKnownMarketplaces` if present.

### 2. Enable plugins and configure env

Easiest path — run the installer from the target project root (it does steps 1–2 and 4's prerequisites for you, and also writes the `cp8` MCP entry from step 3 into the project's `.mcp.json`):

```bash
<path-to>/software-dev-agentic/scripts/install-plugin.sh                       # auto-detects platform from codebase markers
<path-to>/software-dev-agentic/scripts/install-plugin.sh --platform=ios-swift # explicit; --local for a personal override; --dry-run to preview
```

The installer writes the committed, team-shared `.claude/settings.json` by default — teammates inherit the config on repo trust. Use `--local` to write `.claude/settings.local.json` (personal, gitignored) instead. Edit manually to override any value:

```json
{
  "enabledPlugins": {
    "cipherpol-aegis@cipherpol": true,
    "cipherpol-8@cipherpol": true,
    "cipherpol-9@cipherpol": true
  },
  "env": {
    "CIPHERPOL_PLATFORM": "flutter",
    "CIPHERPOL_PROJECT": "mobile-talenta"
  },
  "skillListingBudgetFraction": 0.03
}
```

`cipherpol-9` is optional — a generic plan-then-build orchestrator independent of platform/persona (see [What's included](#whats-included)). Omit it if you only need the developer/qa/aegis personas. To add it standalone:

```bash
claude plugin install cipherpol-9@cipherpol --scope project
```

| Key | Values | Purpose |
|---|---|---|
| `CIPHERPOL_PLATFORM` | kms_id: `flutter` · `ios` · `android` · `web` | KMS scope for platform knowledge queries. Note: `--platform=` takes the platform *id* (`ios-swift`, `android-kotlin`, `web-nextjs`); the installer maps id → kms_id via `cipherpol.json` and writes the kms_id here |
| `CIPHERPOL_PROJECT` | `mobile-talenta` · `talenta-ios` · `talenta-mobile-android` · `flex-mobile` · `jurnal` · `qontak-crm` · `qontak-chat` · any string | KMS scope for project-specific knowledge |
| `CIPHERPOL_THINKER_MODEL` | `cost-saving` · unset/anything else = `optimized` (default) | Toggles planner/strategist model: `cost-saving` overrides to `sonnet`, `optimized` uses each agent's frontmatter default (`opus`). Read by `developer-plan-feature`, `developer-groom-ticket`, and `aegis-cipherpol-status` |
| `skillListingBudgetFraction` | `0.03` (recommended) | Fraction of context budget reserved for skill listing |

`CIPHERPOL_PLATFORM` and `CIPHERPOL_PROJECT` are read by every agent via `detect-platform` before making KMS calls. If both `env` and `CLAUDE.md` are set and disagree, the env var takes precedence and `/aegis-cipherpol-status` will flag the conflict.

### 3. Wire the KMS MCP server (user scope, once per machine)

`scripts/install-plugin.sh` already writes the `cp8` server into the project's `.mcp.json` — no manual step needed for a single project. The manual registration below is only required for machine-wide use outside any single project. Register it at user scope in `~/.claude.json` under `mcpServers`:

```json
"cp8": {
  "type": "stdio",
  "command": "bash",
  "args": [
    "-c",
    "latest=$(ls \"$HOME/.claude/plugins/cache/cipherpol/cipherpol-8\" 2>/dev/null | sort -t. -k1,1n -k2,2n -k3,3n | tail -1) && exec bash \"$HOME/.claude/plugins/cache/cipherpol/cipherpol-8/$latest/kms/server.sh\""
  ],
  "env": {}
}
```

| Env | Default | Purpose |
|---|---|---|
| `CP8_ENABLE_LOGGING` | `false` | Enable MCP server request/response logging |
| `CP8_LOG_MAX_MB` | `10` | Max log file size in MB before rotation |

Set these in `~/.claude/settings.json` under `env` to apply globally (see Step 3).

> **Migrating from `kms`?** Remove any `kms` entry from `.mcp.json` or `~/.claude.json` and replace with the `cp8` entry above.

### 4. Activate

Restart Claude Code so the newly installed plugins load, then verify with `/aegis-cipherpol-status`.

### Verify & Troubleshoot

Run `/aegis-cipherpol-status` first — it has zero dependencies and is the fastest signal that setup succeeded: platform/project resolution, plugin versions, and KMS connectivity in one report.

If that surfaces install-level problems instead (plugin not installed, `cp8` MCP server not registered, marketplace missing), run `/aegis-installer-doctor` — it audits the plugin, KMS, `CLAUDE.md`, settings, and GitHub CLI auth.

If `install-plugin.sh` fails to auto-detect your platform, it prints the exact remedy — re-run with an explicit `--platform=<id>` (see `cipherpol.json` for valid ids).

### 5. Seed project knowledge

The plugin ships with platform-level patterns pre-seeded. Add your project's specific knowledge (feature inventory, deviations, API endpoints) manually via the `kms_upsert` MCP tool exposed by `cp8`. Bulk seeding and codebase extraction (`/kms-seed`, `/kms-extract-codebase`) are maintainer-only tooling in this repo — not shipped to downstream projects.

### Updates

```
/plugin marketplace update cipherpol
```

---

## What's included

Three personas ship in the single `cipherpol-aegis` plugin: **developer** (feature construction, ticket/Jira lifecycle, debugging, Figma/system-design), **qa** (test case + automation generation), and **aegis** (installer/health-check tooling for this toolkit itself). The former standalone debugger and tracker personas were folded into developer — debugging now lives in `developer-debug-*` agents, ticket/Jira work in `developer-jira-ticket-*` / `developer-adjust-ticket-*` agents. Standalone architecture-compliance auditing (the old `auditor` persona) is not currently part of the shipped personas.

A separate plugin, `cipherpol-9`, ships a generic plan-then-build orchestrator usable on any task, independent of platform or persona.

### Agents — by persona

**developer** — feature construction across CLEAN layers, Jira/ticket lifecycle, debugging, and Figma/system-design integration

*Feature planning & building*

| Agent | Purpose |
|---|---|
| `developer-feature-intent-strategist` | Gather feature intent, detect existing runs, extract Figma URLs, route via Decision block |
| `developer-feature-convergence-strategist` | Validate planner findings each round, drive convergence, synthesize plan.md + context.md |
| `developer-domain-planner` / `developer-data-planner` / `developer-pres-planner` / `developer-app-planner` | Read-only layer discovery (Domain / Data / Presentation / App) |
| `developer-feature-worker` | Execute an approved plan for Domain, Data, Presentation, App layers |
| `developer-ui-worker` | Execute the UI layer (Screen/Component/Navigator) after `developer-feature-worker` |
| `developer-backend-worker` | Build Domain + Data layers directly, no sub-agents |
| `developer-test-worker` | Route test creation to the correct layer procedure |
| `developer-breakdown-strategist` | Clarify requirements into a multi-ticket breakdown or a single enriched ticket |
| `developer-rfc-writer` | Write RFC + breakdown from a converged plan |
| `developer-doc-resolve-worker` | Resolve a Jira/Confluence/URL/local doc source into plain text |

*Ticket & Jira lifecycle (formerly the "tracker" persona)*

| Agent | Purpose |
|---|---|
| `developer-jira-ticket-worker` | Create Jira tickets under an epic from a platform breakdown list |
| `developer-ticket-write-worker` | Write approved ticket data as local `TICKET-NNN.md` files |
| `developer-push-new-tickets-worker` | Push local ticket files as new Jira issues under a parent |
| `developer-sync-ticket-worker` | Sync a local ticket file to an existing Jira ticket |
| `developer-groom-strategist` | Discuss and groom a Jira ticket against the codebase |
| `developer-adjust-ticket-gather-worker` / `developer-adjust-ticket-write-worker` | Gather session context, then write the Session Adjustment section of a ticket |

*Debugging (formerly the "debugger" persona)*

| Agent | Purpose |
|---|---|
| `developer-debug-strategist` | Route a bug report to the right debug worker(s) |
| `developer-debug-worker` | Trace a runtime error through CLEAN layers to its root cause |
| `developer-debug-log-worker` | Add or remove debug instrumentation logs |
| `developer-debug-ts-classify-worker` | Classify a Talenta mobile issue (api/anr/crash/other) and trace root cause |
| `developer-debug-ts-firebase-worker` | Fetch Firebase Crashlytics events for a Talenta issue |
| `developer-debug-ts-loki-query-worker` / `developer-debug-ts-loki-live-tracking-worker` | Query Talenta production / geolocation logs from Grafana Loki |
| `developer-debug-ts-log-analyzer-worker` | Analyze Mekari Log entries into a timeline and root cause |
| `developer-debug-ts-fix-worker` | Implement a chosen fix for a Talenta mobile issue |

*Figma & system design*

| Agent | Purpose |
|---|---|
| `developer-figma-validate-worker` / `developer-figma-fetch-worker` / `developer-figma-group-worker` | Validate Figma URLs, fetch frames, group into UIStacks |
| `developer-uistack-align-worker` | Align a fetched UIStack to the project's design system |
| `developer-sysdesign-extract-worker` / `developer-sysdesign-component-extract-worker` / `developer-sysdesign-consolidate-worker` | Extract Screen/Component system design docs and consolidate into a Flow design |

**qa** — test case and automation generation

| Agent | Purpose |
|---|---|
| `qa-testcase-worker` | Generate, regenerate, and impact-analyze mobile UI test cases (Gherkin-step CSVs) from Jira, Confluence, Figma, or code diffs |
| `qa-automation-worker` | Create Patrol UI tests (Dart) from test case CSVs |
| `qa-debug-worker` | Debug failing Patrol tests — reproduce, native-tree diagnosis, fix, validate, record new failure patterns |
| `qa-sync-worker` | Idempotently sync the canonical test case corpus to the Pokayoke SDET platform |

**aegis** — installer and health-check tooling for this toolkit itself; ships no standalone agents (its skills call the KMS MCP tools and Bash directly — see Skills below)

---

### Skills — by persona

**developer**

| Skill | Purpose |
|---|---|
| `/developer-issue` | Create or pick up a GitHub Issue, create branch, update backlog |
| `/developer-jira-ticket` | Create Jira tickets under an epic from a platform breakdown list |
| `/developer-adjust-ticket` | Update the Session Adjustment section of one or more locally fetched tickets |
| `/developer-breakdown-requirement` | Turn a requirement into Jira tickets — multi-ticket breakdown or a single enriched ticket |
| `/developer-groom-ticket` | Discuss and groom a locally fetched Jira ticket against the codebase |
| `/developer-rfc` | Generate an RFC + breakdown from a Jira epic + PRD + optional design |
| `/developer-brainstorming` | Explicit design/brainstorm entry point — dialogue, design proposal, spec, then routes to build |
| `/developer-brainstorm-build-feature` | Brainstorm then build — brainstorming followed by build-feature on approval |
| `/developer-plan-feature` | Plan a feature — convergence planning loop, then interactive approval |
| `/developer-build-feature` | Build or resume an approved feature plan |
| `/developer-plan-build-feature` | Plan then build in one flow |
| `/developer-build-from-ticket` | One-shot, non-interactive feature build from a Jira ticket key/URL |
| `/developer-backend` | Build Domain + Data layers only |
| `/developer-debug` | Explicit debugging entry point — intake, then hands off to `developer-debug-strategist` |
| `/developer-debug-report-ts` | End-to-end Talenta mobile issue investigation — classify, fetch Firebase/Loki data, root-cause, fix |
| `/developer-fetch-figma` | Fetch Figma frames, group by structure, optionally align to the design system |
| `/developer-extract-sysdesign` | Extract or consolidate System Design docs from screen/component entry points |
| `/developer-push-tickets` | Push local ticket files to Jira — create fresh or sync existing |
| `/developer-clear-runs` | Remove stale run state from `.claude/agentic-state/developer/feature-plans/` |

**qa**

| Skill | Purpose |
|---|---|
| `/qa-generate-testcase` | Generate, regenerate, or impact-analyze Gherkin test case CSVs from Jira, Confluence, Figma, or diffs |
| `/qa-generate-automation` | Create Patrol UI tests (Dart) from an approved test case CSV |
| `/qa-debug-automation` | Debug a failing Patrol test to a clean pass |
| `/qa-sync-testcase` | Sync test cases to the Pokayoke SDET platform (dry-run by default) |

**aegis**

| Skill | Purpose |
|---|---|
| `/aegis-cipherpol-status` | Full CipherPol health check — platform, project, plugin versions, KMS connectivity, knowledge coverage |
| `/aegis-installer-doctor` | Audit the plugin setup — plugin, KMS, CLAUDE.md, settings, GitHub CLI auth |

**cipherpol-9** (separate plugin — generic plan-then-build orchestration for any task)

| Skill | Purpose |
|---|---|
| `/cp9-rob-lucci` | Discover, then plan, then build — discovery loops until you say go, then writes and executes a plan |

Repo-maintenance skills (`/kms-seed`, `/kms-extract-codebase`, `/release`, and others under `.claude/skills/`) are internal to this repo and not shipped to downstream projects — see [`CONTRIBUTING.md`](CONTRIBUTING.md).

---

## Recommended Workflows

### Workflow 1 — Jira Ticket Lifecycle (developer persona)

#### 1a — Create Jira Tickets from PRD

**What you need:** Atlassian MCP authenticated · Jira epic key · platform breakdown list

```
/developer-jira-ticket

epic_key: PROJ-1234
cloud_id: yourcompany.atlassian.net
project_key: PROJ
prd_source: https://yourcompany.atlassian.net/wiki/spaces/ENG/pages/123456789/Feature+PRD

breakdown:
- [ADR] [UI+API] Show location marker on map: 2 days
- [iOS] [UI+API] Show location marker on map: 2 days
```

#### 1b — Update Ticket Progress

```
Session update:

Work items completed:
- Migrated GetLocationListUseCase to new datasource pattern

/developer-adjust-ticket path/to/TICKET-123.md
```

---

### Workflow 2 — Developer Persona: Groom then build

**Step 1 — Fetch the ticket locally** via Atlassian MCP.

**Step 2 — Groom the ticket**

```
We have some things to address:

1. Cache mechanism in Connection.swift — keep, improve, or replace?
2. Some APIs still use the old pattern — need migration

/developer-groom-ticket path/to/TICKET-123.md
```

**Step 3 — Start a fresh session** (`/clear` or new Claude Code session).

**Step 4 — Plan and build**

```
Let's work on the work items in this ticket.

/developer-plan-feature path/to/TICKET-123.md
```

**Step 5 — Update ticket progress**

```
/developer-adjust-ticket path/to/TICKET-123.md
```

---

## Architecture

All agents enforce Clean Architecture:

```
Presentation  →  Domain  ←  Data
```

- **Domain** — pure business logic, zero framework imports. Entities, use cases, repository interfaces.
- **Data** — implements domain interfaces. Remote/DB data sources, mappers, repository implementations.
- **Presentation** — StateHolder (ViewModel / BLoC / Presenter), UI screens, navigation. Depends only on domain.

| Platform | Language | State management |
|---|---|---|
| Flutter | Dart | BLoC / Cubit |
| iOS | Swift | ViewModel + Coordinator |
| Android | Kotlin | Presenter |
| Web | TypeScript | Custom hooks |

Platform pattern knowledge lives in ChromaDB (primary via KMS MCP). Agents always query with `platform=$CIPHERPOL_PLATFORM`.

---

## Repo structure

```
cipherpol-aegis/   ← agents + skills for the developer, qa, and aegis personas
cipherpol-8-kms/   ← KMS MCP server source (ChromaDB-backed knowledge)
cipherpol-9/       ← generic plan-then-build orchestration plugin
dist/              ← built plugin output, committed and regenerated by scripts/build-plugin.sh
docs/              ← design docs, principles, initiatives, evaluation logs
scripts/           ← build-plugin.sh, install-plugin.sh, validate.sh, setup-hooks.sh
.claude/           ← internal tooling for maintaining this repo (not shipped downstream)
cipherpol.json     ← canonical platform/project registry (id → kms_id + detection markers)
```

See [`CONTRIBUTING.md`](CONTRIBUTING.md) for the full repo map, workflow, and how to add a new agent, skill, or persona.

---

## Design docs

- [`docs/principles/agentic/agentic-design-principles.md`](docs/principles/agentic/agentic-design-principles.md) — architecture philosophy and core design principles
- [`docs/principles/agentic/agentic-conventions.md`](docs/principles/agentic/agentic-conventions.md) — component types, naming conventions, authoring rules, decision rules
- [`docs/principles/kms/kms-design-principles.md`](docs/principles/kms/kms-design-principles.md) — KMS design goals and core principles
- [`docs/principles/kms/kms-conventions.md`](docs/principles/kms/kms-conventions.md) — path conventions, metadata schema, discipline vocab, retrieval protocol
- [`docs/principles/kms/kms-seeding.md`](docs/principles/kms/kms-seeding.md) — source registration, incremental seeding, seeding workflow

---

## .gitignore recommendations

```gitignore
.claude/agentic-state/
.claude/settings.local.json
```

`install-plugin.sh` adds both entries automatically.

---

## Contributing

Working on this repo itself, not just installing it downstream? Start with [`CONTRIBUTING.md`](CONTRIBUTING.md) — quickstart, repo map, workflow, and how to add a new agent, skill, or persona.

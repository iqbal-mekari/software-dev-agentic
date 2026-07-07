# Internal Agents

Internal tooling for maintaining this repo, not shipped downstream. `scripts/validate.sh` handles the mechanical convention checks (frontmatter keys, `name` == filename, path existence, build/marketplace/VERSION sync); the agents below handle the judgment work — convention nuance, structural intent, design consults, and knowledge-base upkeep.

## agentic-* — repo convention tooling

| Agent | Purpose |
|---|---|
| `agentic-scaffold-worker` | Design and scaffold new agentic components — consults on whether the need calls for a skill, worker, strategist, or persona, then generates correctly structured file(s) |
| `agentic-migrate-worker` | Migrate an existing agent or skill file to comply with conventions — identifies violations, confirms fixes with the user, then applies them |
| `agentic-audit-worker` | Audit structural integrity of a persona, agent, or skill — verifies referenced skills, agents, and reference docs actually exist on disk |
| `agentic-arch-review-worker` | Audit agent and skill files for convention compliance — frontmatter, Grep-first rules, isolation, model selection, naming, reference path correctness |
| `agentic-consult-worker` | Consult on an existing persona, agent, or skill structure — helps reason through adjustments before taking action, then hands off to the right tool |
| `agentic-generate-platform-worker` | Scan a downstream repo and generate or sync platform reference impl files and contract skills |

## kms-* — knowledge management system tooling

| Agent | Purpose |
|---|---|
| `kms-seed-orchestrator` | Orchestrates KMS seeding — reads `sources.yaml`, applies filters, spawns `kms-seed-worker` per source (or `kms-source-detect-worker` for `--add`) |
| `kms-seed-worker` | Seeds a single knowledge source — checks accessibility, runs `seed_kms.py`, updates `last_seeded` in `sources.yaml` |
| `kms-source-detect-worker` | Detects the type of a new knowledge source, proposes a `sources.yaml` entry, confirms with the user, and registers it |
| `kms-source-audit-worker` | Audits knowledge-source files against `kms-knowledge-source-rules.md` — frontmatter facets, headings, naming, duplicate slugs |
| `kms-contribute-orchestrator` | Finds loose drafts in `_inbox/`, spawns `kms-classify-worker` per draft to normalize each into a canonical file |
| `kms-classify-worker` | Infers canonical facets for a loosely-authored draft and writes it to its canonical path with correct frontmatter |
| `kms-extract-orchestrator` | Orchestrates codebase extraction for one project — reads `repo.yaml`, spawns `kms-extract-worker` per doc type |
| `kms-extract-worker` | Scans a local project codebase and writes one project-reality doc, platform-aware |

## test-worker-* — harness self-tests

| Agent | Purpose |
|---|---|
| `test-worker-double` | Computes N*2 via Bash and returns a result block |
| `test-worker-square` | Computes N^2 via Bash and returns a result block |

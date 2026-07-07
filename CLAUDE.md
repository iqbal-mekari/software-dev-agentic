# CLAUDE.md

**CipherPol** — Multi-platform Claude Code toolkit for Clean Architecture projects.
Distributed as Claude Code plugins via the marketplace. No app to run — this repo is agents, skills, hooks, and architecture reference docs.

Platforms: **web** (Next.js 15) · **ios** (Swift/UIKit) · **flutter** (Dart/BLoC)

## Dev Commands

```bash
# Lint (deterministic; also runs in pre-commit — install once with scripts/setup-hooks.sh)
scripts/validate.sh

# Build plugins → dist/plugins/<name>/
scripts/build-plugin.sh                            # all plugins
scripts/build-plugin.sh --target=cipherpol-aegis   # one plugin (--list for names)

# Install into a downstream project (run from the project root; auto-detects platform)
scripts/install-plugin.sh          # flags: --platform=<id> --project=<id> --local --dry-run (ids: cipherpol.json)

# Test a built plugin locally
claude --plugin-dir dist/plugins/cipherpol-aegis

# Cut a release
/release
```

No app build or test suite — all files are Markdown and Bash. The lint is `scripts/validate.sh`.

## Structure

`cipherpol-aegis/` — agentic personas and skills (`lib/{aegis,developer,qa}/`) · `cipherpol-8-kms/` — KMS knowledge server · `cipherpol-9/` — generic plan-then-build plugin · `dist/plugins/` — built plugins (committed) · `.claude/` — internal tooling (agents, skills) · `docs/` — design docs, observations, perf reports · `scripts/` — build, install, validate, hooks

Full map and contributor checklists: `CONTRIBUTING.md`.

## Workflow

```bash
git checkout -b <type>/<slug>                  # never work on main; feat/ fix/ docs/ chore/
gh issue create --title "..." --body "..."     # new work — or pick up: gh issue view <n>
# reference the issue in commits: "fix(scope): ... (#n)"
```

Then work directly on the relevant files in `cipherpol-aegis/lib/`, run `scripts/validate.sh`, and open a PR.

## Agent Architecture

Required reading: `CONTRIBUTING.md`. Before designing any new agent, worker, or skill, also read `docs/principles/agentic/agentic-design-principles.md` and `docs/principles/agentic/agentic-conventions.md`.

@docs/principles/glossary.md

## Conventions

**Agents** — `name`, `description`, `model`, `tools` required in frontmatter. Orchestrators list sub-agents in `agents:` and never write files directly.

**Skills** — `name`, `description`, `user-invocable: false` required. Single task only, under 30 lines. User-facing skills omit `user-invocable` or set it to `true`.

`scripts/validate.sh` enforces the mechanical parts (frontmatter keys, name == filename, references resolve, collisions); `/agentic-audit` covers the judgment parts.

## Release

Use `/release` — it validates, bumps `VERSION`, prepends `CHANGELOG.md`, commits, tags, rebuilds `dist/plugins/`, commits the build, and pushes `origin` (branch + tags).

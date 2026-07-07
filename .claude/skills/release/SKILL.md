---
name: release
description: Cut a new release of software-dev-agentic — bumps VERSION, prepends a CHANGELOG entry, commits, tags, rebuilds all plugins, and pushes.
user-invocable: true
disable-model-invocation: true
tools: Read, Edit, Bash
---

## Arguments

```
/release [patch|minor|major]
```

- `type` — optional. If omitted, ask the user.

## Steps

### 1 — Run the convention linter

```bash
bash scripts/validate.sh
```

Abort the release if this fails — fix the reported violations first, then re-run.

### 2 — Read current state

```bash
cat VERSION
```

Read the top section of `CHANGELOG.md` to see what's already recorded.

### 3 — Determine next version

If type was not provided, ask:
- `patch` (x.y.Z) — bug fixes, typo corrections, doc clarifications
- `minor` (x.Y.0) — new agents, new skills, new workers, backward-compatible changes
- `major` (X.0.0) — breaking convention changes, renamed/removed files

Increment the appropriate segment. Ask for a brief description of what changed if the user hasn't provided one.

### 4 — Commit pending working-tree changes

Before touching VERSION or CHANGELOG, flush any uncommitted work:

```bash
git status --short
```

If there are staged or unstaged changes:
1. `git diff --name-only HEAD` — list all modified tracked files
2. Group them into logical chunks by area (e.g. agents, skills, docs, kms, scripts). One commit per group.
3. For each group:
   ```bash
   git add <files in group>
   git commit -m "<conventional-commit prefix>(<area>): <short description>"
   ```
4. Untracked files that belong to the release (new agents, new knowledge sources, new skills): stage and commit in the relevant group.

Skip this step if `git status --short` is clean.

### 5 — Update files

**`VERSION`** — overwrite with the new version (single line, no `v` prefix).

**`CHANGELOG.md`** — prepend below the header (`---` separator) using this format:

```
## [X.Y.Z] — YYYY-MM-DD

### Added
- ...

### Changed
- ...

### Fixed
- ...

### Removed
- ...
```

Only include sections that have entries. Use today's date from system context.

### 6 — Commit, tag, and push

```bash
git add VERSION CHANGELOG.md
git commit -m "chore(release): vX.Y.Z"
git tag vX.Y.Z
git push origin main
git push origin --tags
```

### 7 — KMS seed freshness

If knowledge sources under `cipherpol-8-kms/knowledge-sources/` changed since the last release, run `/kms-seed` before building; the check cannot be automated because the seed marker is gitignored.

### 8 — Rebuild and commit all plugins

```bash
bash scripts/build-plugin.sh
git add dist/plugins/
git commit -m "chore(plugin): build vX.Y.Z"
git push origin main
```

Report the version, tag, and push confirmation when done.

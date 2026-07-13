---
name: agentic-migrate
description: Migrate an existing agent or skill file to comply with software-dev-agentic conventions — reads the file, identifies violations against the convention reference, confirms fixes with the user, then applies them. Runs agentic-migrate-worker, then verifies with agentic-arch-review-worker.
user-invocable: true
disable-model-invocation: true
tools: Agent
---

## Arguments

```
/agentic-migrate [file]
```

- `file` — optional. Path to the agent or skill file to migrate. If omitted, the worker will ask.

## Steps

### 1 — Migrate

Spawn `agentic-migrate-worker`.

If `file` was provided, pass it in the spawn prompt: `File: <file>.`
If omitted, pass no arguments — the worker will ask interactively starting at Step 1.

Validate: response must contain a migration report — STOP if no output.

### 2 — Verify

Spawn `agentic-arch-review-worker` with: `Scope: <migrated file path>. Check convention compliance.`

- Clean → confirm fix succeeded
- Violations remain → list as residual and suggest `/agentic-consult` again

### 3 — Report

Migration report + verification result.

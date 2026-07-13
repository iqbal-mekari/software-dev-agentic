---
name: developer-issue
description: Create or pick up a GITHUB Issue (not Jira — for Jira tickets use /developer-jira-ticket) — opens the issue, creates a branch, and updates the local backlog.
allowed-tools: Agent, Bash
user-invocable: true
disable-model-invocation: true
---

## Arguments

`$ARGUMENTS` — issue title (new issue) or issue number (pick up existing).

## Step 0 — Preflight

```bash
gh auth status 2>&1
```

If not logged in (or `gh` is not installed) — stop immediately:
> GitHub CLI is not authenticated. Run `gh auth login` and re-run.

## Steps

Spawn `developer-issue-worker` using the Agent tool with:

> <$ARGUMENTS>

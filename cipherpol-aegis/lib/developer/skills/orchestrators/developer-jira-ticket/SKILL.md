---
name: developer-jira-ticket
description: Create Jira tickets under an epic from a platform breakdown list — fetches PRD and optional Figma context, generates requirement-focused descriptions, and creates tickets via Atlassian MCP.
user-invocable: true
disable-model-invocation: true
allowed-tools: Agent
---

## Arguments

`$ARGUMENTS` — optional. Pass epic key, PRD source, and/or breakdown inline. If omitted, the worker will ask interactively.

## Step 0 — Preflight

Confirm `mcp__atlassian__createJiraIssue` is available. If not — stop immediately:
> Atlassian MCP is not configured. Enable the `atlassian` MCP server and re-run.

## Steps

Spawn `developer-jira-ticket-worker` with:

> <$ARGUMENTS>

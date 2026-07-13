---
name: aegis-installer-doctor
description: Audit the CipherPol plugin setup in a downstream project — checks plugin installation, marketplace config, settings, CLAUDE.md markers, cp8 MCP registration, and GitHub CLI auth. Install-level checks only — does not test live KMS connectivity; use /aegis-cipherpol-status for that.
user-invocable: true
disable-model-invocation: true
allowed-tools: Bash, Read, Glob
---

Audit the plugin setup. Collect all results, then print a single formatted report. Do not auto-fix — only diagnose and suggest.

This is an install-level audit only — it does not call any KMS MCP tool, so it cannot tell you whether `cp8` is actually reachable at runtime. For live KMS connectivity and knowledge coverage, run `/aegis-cipherpol-status`.

## Checks

### 1. Plugin installed

```bash
cat .claude/settings.json 2>/dev/null
```

Check both `cipherpol-aegis` and `cipherpol-8` are in `enabledPlugins` and installed.

```bash
claude plugin list 2>/dev/null | grep cipherpol || true
```

- Pass: both `cipherpol-aegis` and `cipherpol-8` present in `settings.json` and installed
- Warn: present in `settings.json` but not yet installed — run the install command
- Fail: either plugin missing from `settings.json`

### 2. Marketplace configured

Check `~/.claude/settings.json` (global) for `extraKnownMarketplaces`:

- Pass: `hndhr/software-dev-agentic` present
- Fail: missing — run: `claude plugin marketplace add hndhr/software-dev-agentic`

### 3. skillListingBudgetFraction set

```bash
grep "skillListingBudgetFraction" .claude/settings.json 2>/dev/null || true
grep "skillListingBudgetFraction" .claude/settings.local.json 2>/dev/null || true
```

Written to `.claude/settings.json` by `install-plugin.sh` (a personal override may live in `.claude/settings.local.json` — check it as fallback before warning).

- Pass: present in either file (recommended: 0.03)
- Warn: missing from both — skill descriptions will be truncated; add `"skillListingBudgetFraction": 0.03` to `.claude/settings.json`

### 4. CLAUDE.md managed markers

Check `CLAUDE.md` for `<!-- BEGIN software-dev-agentic -->` and `<!-- END software-dev-agentic -->`.

- Pass: both present
- Warn: one present but not the other
- Fail: neither present

### 5. .gitignore — agentic-state + personal settings

```bash
grep -q "agentic-state" .gitignore && echo "state: present" || echo "state: missing"
grep -qF ".claude/settings.local.json" .gitignore && echo "local: present" || echo "local: missing"
```

- Pass: both `.claude/agentic-state/` and `.claude/settings.local.json` in `.gitignore`
- Warn: either missing — `install-plugin.sh` adds both; or add them manually

### 6. GitHub CLI auth

```bash
gh auth status 2>&1
```

- Pass: contains "Logged in"
- Fail: not logged in or `gh` not installed

### 7. cp8 MCP server registered

```bash
cat .mcp.json 2>/dev/null | python3 -c "import sys,json; d=json.load(sys.stdin); print('registered' if 'cp8' in d.get('mcpServers',{}) else '')" 2>/dev/null || true
cat ~/.claude.json 2>/dev/null | python3 -c "import sys,json; d=json.load(sys.stdin); print('registered' if 'cp8' in d.get('mcpServers',{}) else '')" 2>/dev/null || true
```

- Pass: `mcpServers.cp8` present in either `.mcp.json` (project scope) or `~/.claude.json` (user scope)
- Fail: absent from both — re-run `scripts/install-plugin.sh`, or add an `mcpServers.cp8` entry to `.mcp.json` manually

This only checks that the entry exists — it does not confirm the server actually starts or answers. For that, run `/aegis-cipherpol-status`.

## Report format

```
CipherPol doctor
──────────────────────────────────────────
✓  plugin        cipherpol-aegis@10.12.0 + cipherpol-8@10.12.0 installed
✓  marketplace   hndhr/software-dev-agentic configured
⚠  budget        skillListingBudgetFraction missing — add 0.03 to .claude/settings.json
✓  CLAUDE.md     managed markers found
✓  .gitignore    agentic-state/ present
✓  gh auth       logged in
✓  cp8 MCP       registered in .mcp.json
──────────────────────────────────────────
1 warning
```

Rules:
- `✓` pass · `⚠` warning (non-blocking) · `✗` error (breaks functionality)
- Each line: symbol · category (padded to 14 chars) · message · fix command if applicable
- Summary: error + warning counts. If all pass: `All checks passed.`

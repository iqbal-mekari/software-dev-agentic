---
name: build-plugins
description: Rebuild all plugins and push — without cutting a release.
user-invocable: true
disable-model-invocation: true
tools: Read, Bash
---

## Steps

### 1 — KMS seed freshness

If knowledge sources under `cipherpol-8-kms/knowledge-sources/` changed since the last build, run `/kms-seed` before building. This check isn't fully automatable: `last_seeded` in `cipherpol-8-kms/sources.yaml` is git-tracked (not gitignored), so compare its date against recent commits touching `knowledge-sources/` if you're unsure whether a reseed is needed.

### 2 — Rebuild and commit all plugins

```bash
bash scripts/build-plugin.sh
git status --short dist/plugins/
```

If the rebuild produced no diff (clean `git status --short dist/plugins/`), skip the commit and push below — report that `dist/plugins/` was already current. Otherwise:

```bash
git add dist/plugins/
git commit -m "chore(plugin): build $(cat VERSION)"
git push origin main
```

Report the push confirmation when done.

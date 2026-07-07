---
name: build-plugins
description: Rebuild all plugins and push — without cutting a release.
user-invocable: true
disable-model-invocation: true
tools: Read, Bash
---

## Steps

### 1 — KMS seed freshness

If knowledge sources under `cipherpol-8-kms/knowledge-sources/` changed since the last build, run `/kms-seed` before building; the check cannot be automated because the seed marker is gitignored.

### 2 — Rebuild and commit all plugins

```bash
bash scripts/build-plugin.sh
git add dist/plugins/
git commit -m "chore(plugin): build $(cat VERSION)"
git push origin main
```

Report the push confirmation when done.

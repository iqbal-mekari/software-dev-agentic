# knowledge-sources

Raw knowledge documents — the source material that gets seeded into ChromaDB.

Files here can be any format: `.md`, `.pdf`, `.txt`. Origin can be anything: exported from Confluence, downloaded from the web, written locally.

## Structure

Three top-level scopes, each a **3-level path** — no `area` segment (removed 2026-07-03):

```
knowledge-sources/
  universal/                          # Cross-platform, cross-project knowledge
    {discipline}/{artifact}.md

  platform/                           # Platform-specific knowledge (shared across projects)
    {platform}/                       # android | flutter | ios | web
      {discipline}/{artifact}.md

  projects/                           # Project-specific knowledge (overrides platform)
    {project}/                        # open vocabulary — current dirs: flex-mobile, mobile-talenta, talenta-ios, talenta-mobile-android
      {discipline}/{artifact}.md
```

Example: `platform/flutter/engineering/standard-architecture.md`, `projects/mobile-talenta/engineering/feature-inventory.md`. Design-system catalogs use `discipline: design` with `tags: [design-system]` — there is no separate `area` facet.

### Resolution cascade

When a node exists at multiple scopes, the most specific wins:
`project` → `platform` → `universal`

**This file only summarizes placement — it is not the authoring reference.** For discipline values, frontmatter facets (`layer`, `owner`, `tags`), the `##`-chunking contract, and full naming/placement rules, see [`../docs/kms-knowledge-source-rules.md`](../docs/kms-knowledge-source-rules.md) — the single source of truth, kept in sync with `domain/sources/directory.py` and `domain/schema.py`.

## How to register a source

After adding a file here, register it in `kms/sources.yaml` or run:

```bash
python -m kms.scripts.seed_kms --db-path /path/to/chroma --add kms/knowledge-sources/platform/flutter/design/mekari-pixel.md
```

The seed runner auto-detects the type and prompts for confirmation before registering.

## Notes

- Files here are the bootstrap source — after seeding, ChromaDB is authoritative
- Unstructured files (PDF, TXT) require a parser adapter before they can be seeded — see `kms/domain/sources/`
- Markdown files with valid frontmatter (`discipline`, `topic`, `pattern`) are picked up by `MarkdownSource` directly

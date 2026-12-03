# Domain Docs

How the engineering skills should consume this repo's domain documentation when exploring the codebase.

## Before exploring, read these

- **`GLOSSARY.md`** at the repo root, or
- **`CONTEXT-MAP.md`** at the repo root if it exists — it points at one `CONTEXT.md` per context. Read each one relevant to the topic.
- **`docs/adr/`** — read ADRs that touch the area you are about to work in.

If any of these files don't exist, **proceed silently**. Don't flag their absence; don't suggest creating them upfront. The `/domain-modeling` skill creates them lazily when terms or decisions actually get resolved.

## File structure

This repo is **single-context**:

```
/
├── GLOSSARY.md
├── docs/adr/
```

## How to use it

- When a new domain term is coined or an existing one is clarified, update `GLOSSARY.md`.
- When a decision with lasting consequences is made (API surface, code generation, testing strategy), record an ADR under `docs/adr/` using the next sequential number.

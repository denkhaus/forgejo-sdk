# forgejo-sdk

Go SDK for the Forgejo API (`github.com/denkhaus/forgejo-sdk/forgejo/v2`).
Fork of `mvdkleijn/forgejo-sdk`, re-declared under the denkhaus module path so
consumers can require it directly without a replace directive.

- Module: `forgejo/` (handwritten API wrappers) + `forgejo/models/`
  (go-swagger generated from `swagger.v1.json` — gitignored, downloaded from
  the running Forgejo instance).
- Tag scheme: `forgejo/vX.Y.Z-forgejo-<forgejo version>` — the forgejo
  suffix names the instance release the API surface mirrors.
- Versioned docs: `V15_UPGRADE.md`, `V16_*.md` document each instance
  upgrade; new upgrades follow the same pattern (`V17_*`).
- Upstream: `codeberg.org/mvdkleijn/forgejo-sdk` (module path upstream is
  unchanged; only this fork is re-declared).
- Push targets: `origin` (git.cluster.mirtuell.net/denkhaus/forgejo-sdk) and
  `github` (github.com/denkhaus/forgejo-sdk) — GitHub is NOT an automatic
  mirror, push both explicitly. The Go module proxy serves tags from GitHub.

## Lifecycle recipes (module-mode justfile)

The justfile is in module mode: the root `justfile` declares domain modules
under `just/`, every recipe is invoked as `just <module> <recipe>` (run `just`
to list them all). Logic lives in `scripts/*.nu`; recipes stay thin wrappers.

- `just bootstrap` — enforcement gate: installs mise (if missing), provisions the pinned toolset, resolves every binary, installs git hooks (idempotent)
- `just go build` / `just go vet` / `just go clean` — build, vet and clean targets (always `GOWORK=off`: the SDK is self-contained and must not inherit a dev workspace)
- `just forgejo` — full test suite against a fresh local Forgejo instance (release pinned in `scripts/test_instance.nu`; binary download cached in `test-cache/`, always stopped afterwards)
- `just forgejo up` / `just forgejo down` / `just forgejo test` — instance lifecycle steps for an iterative loop
- `just lint` — lint-nu over every `scripts/*.nu` (also wired into pre-commit)
- `just lint go` — gofumpt (-extra) + golangci-lint (both go run invocation-pinned)
- `just secrets` — betterleaks over staged changes (pre-commit secrets gate)
- `just swagger` — install go-swagger + regenerate `forgejo/models` from `swagger.v1.json`

## Conventions

- **Models are generated** (`forgejo/models/`, go-swagger) — never edit by
  hand; regenerate via `just swagger` after swapping `swagger.v1.json`.
- **Wrappers are handwritten** (`forgejo/*.go`, one file per API area) —
  they own status-code interpretation and error messages.
- **Tests hit a live local instance** (`newTestClient()`, test01/test01 on
  localhost:3000) — never mock the HTTP layer. Forgejo 17 serves the global
  issue search from the bleve indexer: poll (`require.Eventually`) instead of
  fixed sleeps when asserting freshly created records.
- **Test instances must be stateless per suite run** — tests assume a fresh
  instance; `just forgejo` wipes and reboots. Never reuse a running instance
  across suite runs (accumulated orgs/notifications break isolation).
- **The suite always stops the instance** — including on failure
  (`scripts/run_tests.nu` keeps the exit code through shutdown).
- **GOWORK=off everywhere** — Makefile/just/CI pin it; the SDK must build
  identically inside and outside a dev workspace.
- **Scripts** are Nushell (`.nu`) only — create/use `.nu` scripts, not Python
  or bash. Every `scripts/*.nu` is gated by lint-nu (`just lint`, pre-commit).
- **betterleaks** is mise-managed here (no go.mod tool directive), resolved
  through mise in the pre-commit hook.

<!-- seeds:start -->
## Issue Tracking (Seeds)
<!-- seeds-onboard:v0.14.0 -->
<!-- seeds-onboard-schema:7 -->

This project uses [Seeds](https://github.com/denkhaus/seeds) v0.14.0 for git-native issue tracking.

**At the start of every session**, run:
```
seeds prime
```

This injects session context: rules, command reference, and workflows. Pass `--format json|compact|markdown|plain|ids` on any command for agent-friendly output.

**Quick reference:**
- `seeds ready` — Find unblocked work
- `seeds search <query>` — Full-text search across titles + descriptions
- `seeds create --title "..." --type task --priority 2` — Create issue
- `seeds update <id> --status in_progress` — Claim work
- `seeds update <id> --append-description <text>` — Extend a seed's narrative (appends, never replaces)
- `seeds close <id>` — Complete work
- `seeds dep add <id> <depends-on>` — Add dependency between issues
- `seeds sync` — Sync with git (run before pushing)

### Planning
Use `seeds plan` when work is large or ambiguous enough that an LLM benefits from structured decomposition. Submit spawns one child seed per step; `step.blocks` uses forward semantics (step i with `blocks: [j]` means step i blocks step j, and step j gets step i's id in its `blockedBy`).

- `seeds plan templates` — List built-ins (`feature`, `bug`, `refactor`) plus custom templates
- `seeds plan prompt <seed-id>` — Emit a structured prompt the LLM fills
- `seeds plan submit <seed-id> --plan <file>` — Validate + spawn child seeds
- `seeds plan show <pl-id>` — View sections, children, sub-plans
- `seeds plan edit <id> [--name | --section <name> <text> | --step <i> --title/--priority/--type]` — In-place field edits; bumps revision
- `seeds plan outcome <pl-id> --result success|partial|failure` — Record outcome (storage-only)
- `seeds plan review <pl-id> --by <name>` — Record reviewer (informational)

### Before You Finish
1. Close completed issues: `seeds close <id>`
2. File issues for remaining work: `seeds create --title "..."`
3. Sync and push: `seeds sync && git push`
<!-- seeds:end -->

<!-- mulch:start -->
## Project Expertise (Mulch)
<!-- mulch-onboard:v0.1.0 -->

This project uses [Mulch](https://github.com/jayminwest/mulch) v0.1.0 for structured expertise management.

**At the start of every session**, run:
```bash
mulch prime
```

Injects project-specific conventions, patterns, decisions, failures, references, and guides into
your context. Run `mulch prime --files src/foo.ts` before editing a file to load only records
relevant to that path (per-file framing, classification age, and confirmation scores included).

For monolith projects where dumping every record wastes context, set
`prime.default_mode: manifest` in `.mulch/mulch.config.yaml` (or pass `--manifest`) to emit a
quick reference + domain index. Agents then scope-load with `mulch prime <domain>` or
`mulch prime --files <path>`.

**Before completing your task**, record insights worth preserving — conventions discovered,
patterns applied, failures encountered, or decisions made:
```bash
mulch record <domain> --type <convention|pattern|failure|decision|reference|guide> --description "..."
```

Evidence auto-populates from git (current commit + changed files). Link explicitly with
`--evidence-seeds <id>` / `--evidence-gh <id>` / `--evidence-linear <id>` / `--evidence-bead <id>`,
`--evidence-commit <sha>`, or `--relates-to <mx-id>`. Upserts of named records merge outcomes
instead of replacing them; validation failures print a copy-paste retry hint with missing fields
pre-filled.

Run `mulch status` for domain health, `mulch doctor` to check record integrity (add `--fix` to strip
broken file anchors), `mulch --help` for the full command list. Write commands use file locking and
atomic writes, so multiple agents can record concurrently. Expertise survives `git worktree`
cleanup — `.mulch/` resolves to the main repo.

`mulch prune` soft-archives stale records to `.mulch/archive/` instead of deleting them; pass
`--hard` for true deletion. Restore an archived record with `mulch restore <id>`. Do not read
`.mulch/archive/` directly — those records are stale by definition. If you need historical
context, run `mulch search --archived <query>`.

### Before You Finish

If you discovered conventions, patterns, decisions, or failures worth preserving during
this session, record them before closing:

```bash
mulch learn                                                                    # see what files changed
mulch record <domain> --type <convention|pattern|failure|decision|reference|guide> --description "..."
mulch sync                                                                     # validate, stage, commit
```

Skip if no insight surfaced. Unrecorded learnings are lost; ritual filler records are also noise.
<!-- mulch:end -->

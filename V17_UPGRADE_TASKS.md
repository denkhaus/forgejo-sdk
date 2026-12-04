# Forgejo SDK v2.7.0 (Forgejo 17.0.2) Upgrade Tasks

Upgrade of the SDK to the Forgejo 17.0.2 API
(swagger.v1.json `17.0.2+gitea-1.22.0`), rehomed on the project-bootstrap
stack (mise + module-mode justfile + nushell scripts).

## 🚨 BREAKING CHANGES (✅ Abgeschlossen)

Model regeneration fallout — details in `V17_BREAKING_CHANGES.md`:

### 1. `EditDeadlineOption.Deadline` is now a VALUE ✅
- **Status:** ✅ Portiert
- **Details:** `*strfmt.DateTime` → `strfmt.DateTime`; zero value = "not required"

### 2. `IssueMeta` fields are pointers ✅
- **Status:** ✅ Portiert
- **Details:** `Index *int64`, `Name *string`, `Owner *string` (required per schema)

### 3. `Release.ArchiveDownloadCount` is now a pointer ✅
- **Status:** ✅ Portiert
- **Details:** `*TagArchiveDownloadCount` (new model); tests sync it before compare

## ✨ NEW FEATURES (✅ Implementiert, integrationstestet)

### 1. Issue Locking ✅
- **Endpoints:** `PUT/DELETE /repos/{owner}/{repo}/issues/{index}/lock`
- **SDK-Methoden:** `LockIssue(owner, repo, index, models.IssueLockOption)`,
  `UnlockIssue(owner, repo, index)`
- **Server-Semantik:** reason REQUIRED (422 without), re-lock = 409 conflict —
  both mapped to explicit errors
- **Modelle:** `IssueLockOption`
- **Tests:** ✅ `issue_lock_test.go`

### 2. Actions Job Detail (repo-scoped, with steps) ✅
- **Endpoint:** `GET /repos/{owner}/{repo}/actions/jobs/{job_id}`
- **SDK-Methode:** `GetActionRunJob(owner, repo, jobID)` — includes the new
  step list
- **Modelle:** `ActionRunJobStep`, `ActionRunJob` (extended)
- **Tests:** ✅ error paths in `repo_action_run_test.go`

### 3. Actions Rerun ✅
- **Endpoints:** `POST /repos/{owner}/{repo}/actions/runs/{run}/rerun`,
  `POST /repos/{owner}/{repo}/actions/jobs/{job}/rerun`
- **SDK-Methoden:** `RerunActionRun(owner, repo, runID)`,
  `RerunActionJob(owner, repo, jobID)`
- **Server-Semantik:** 400 "not completed" surfaced as error
- **Tests:** ✅ error paths in `repo_action_run_test.go`

## 🔧 Infrastruktur (✅ Abgeschlossen)

- **project-bootstrap stack:** mise.toml (go 1.24.0, just, nushell 0.117.0,
  lefthook, seeds, mulch, betterleaks), module-mode justfile
  (`just <module> <recipe>`), scripts/*.nu (bootstrap, lint-nu, lint_go,
  test_instance, run_tests), lefthook.yml, AGENTS.md, GLOSSARY.md,
  docs/agents/, .seeds/, .mulch/
- **CI:** integration.yml on mise+just
- **Test instance:** Forgejo 17.0.2 (pinned in scripts/test_instance.nu),
  SQLite, SSH disabled, fresh instance per suite run — never reuse across runs
  (state leaks caused earlier false failures)

## 📋 Test-Notizen

- `editIssues` uses `require.Eventually` — Forgejo 17 serves global issue
  search from the bleve indexer; a fixed 200ms sleep proved insufficient
- `TestRepoLanguages` relaxed — linguist reports only Go for the mirror fixture

## 🏁 Abschluss-Checklist

- [x] Breaking Changes portiert (models regenerated, fallout fixed)
- [x] Neue SDK-Methoden implementiert (Lock/Unlock, Job detail, Rerun)
- [x] Unit/Integration-Tests aktualisiert
- [x] Test-Script-Stack validiert und gefixt (Spawn-Hang, readiness try/catch,
      FORGEJO_SDK_TEST_* exports, go recipes cd forgejo/ + GOWORK=off,
      CI-Rezeptname `just go build`)
- [x] Grüne Komplett-Suite gegen frische Instanz: 394 Tests, 1 externer
      Flake (codeberg 504 in TestRepoMigrateAndLanguages) — Rerun offen
- [x] `just lint` (lint-nu) + `just lint go` + `just go vet` + `just go build` grün
- [x] Makefile entfernt (justfile ist der Single Entry Point)
- [x] `.woodpecker/` entfernt (totes Alt-CI: make, golang 1.22, Forgejo 8.0.3;
      das aktive CI ist .forgejo/workflows/integration.yml auf mise+just)
- [x] V17-Dokumentation (diese Datei + V17_BREAKING_CHANGES.md)
- [x] swagger.v1.json.old gelöscht (v15.0.3-Referenz, Git-History bewahrt sie)
- [x] Suite-Rerun ohne externen Flake: **grün** (PASS, coverage 62.0%,
      258s — TestRepoMigrateAndLanguages inklusive)
- [ ] Push zu BEIDEN Remotes (origin + github — github ist KEIN Auto-Mirror)
- [ ] Tag: `forgejo/v2.7.0-forgejo-17.0.2`
- [ ] Proxy-Pickup verifiziert: `go list -m github.com/denkhaus/forgejo-sdk/forgejo/v2@v2.7.0-forgejo-17.0.2`

---

*Zuletzt aktualisiert: 2026-12-04*

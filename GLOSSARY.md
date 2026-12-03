# GLOSSARY

Domain terms for the forgejo-sdk repo. Update when a term is coined or
clarified; record lasting decisions as ADRs under `docs/adr/`.

- **Wrapper**: handwritten Go method on `Client` (`forgejo/*.go`) that calls
  one Forgejo REST endpoint and interprets its status codes. One file per API
  area (e.g. `repo_action_run.go`).
- **Model**: go-swagger-generated struct in `forgejo/models/` mirroring a
  definition in `swagger.v1.json`. Regenerated, never hand-edited.
- **swagger.v1.json**: the Forgejo OpenAPI 2.0 definition of the instance
  release the SDK targets; downloaded from the running instance
  (`https://<host>/swagger.v1.json`), gitignored, only the `.old` reference of
  the previous target stays committed.
- **Tag scheme**: `forgejo/vX.Y.Z-forgejo-<forgejo version>` — the forgejo
  suffix pins the instance release whose API surface the SDK mirrors; module
  path is `github.com/denkhaus/forgejo-sdk/forgejo/v2` (re-declared by this
  fork, so consumers require it directly without a replace directive).
- **Test instance**: ephemeral local Forgejo (release pinned in
  `scripts/test_instance.nu`) booted for the Go test suite; SQLite storage
  under `test/`, SSH disabled, admin user test01/test01.
- **Instance upgrade**: the run that moves the SDK to a new Forgejo release:
  swap `swagger.v1.json`, regenerate models, port wrappers for changed
  endpoints, port tests for changed server semantics, document as `V<NN>_*`.

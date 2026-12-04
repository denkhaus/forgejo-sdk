#!/usr/bin/env nu
# gofumpt check + golangci-lint over the forgejo module (the former make
# ci-lint target). Both tools are go run invocation-pinned, so this works
# wherever go works — no separate install.
#
# Both checks run INSIDE forgejo/: the Go module (and golangci-lint's
# ./... pattern) lives in the subdirectory, not at the repo root.
# GOWORK=off — inherited dev workspaces (go.work) break the ./... pattern
# (same pin as run_tests.nu; AGENTS.md: "GOWORK=off everywhere").
$env.GOWORK = 'off'

cd forgejo

let unformatted = (go run mvdan.cc/gofumpt@v0.7.0 -extra -l . | complete)
if ($unformatted.exit_code != 0) or ($unformatted.stdout | is-not-empty) {
    print -e 'not gofumpt-ed:'
    print -e $unformatted.stdout
    exit 1
}
print 'gofumpt ... done'

let lint = (go run github.com/golangci/golangci-lint/cmd/golangci-lint@v1.63.4 run --timeout 5m | complete)
if ($lint.exit_code != 0) {
    print -e $lint.stdout
    print -e 'does not pass golangci-lint'
    exit ($lint.exit_code)
}
print 'golangci-lint ... done'

#!/usr/bin/env nu
# gofumpt check + golangci-lint over the forgejo module (the former make
# ci-lint target). Both tools are go run invocation-pinned, so this works
# wherever go works — no separate install.

let unformatted = (go run mvdan.cc/gofumpt@v0.7.0 -extra -l ./forgejo | complete)
if ($unformatted.exit_code != 0) or ($unformatted.stdout | is-not-empty) {
    print -e 'not gofumpt-ed:'
    print -e $unformatted.stdout
    exit 1
}
print 'gofumpt ... done'

let lint = (go run github.com/golangci/golangci-lint/cmd/golangci-lint@v1.63.4 run --timeout 5m | complete)
if ($lint.exit_code != 0) {
    print -e 'does not pass golangci-lint'
    exit ($lint.exit_code)
}
print 'golangci-lint ... done'

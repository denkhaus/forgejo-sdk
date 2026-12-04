# Go module — build, vet and static-analysis targets for the Go codebase.
# The full test suite (which needs a live test instance) lives in the
# forgejo module.
#
# Module recipes run with cwd = this module's directory (just/); each recipe
# `cd`s to justfile_directory() first. See the root justfile header for the
# recipe-doc convention.

ROOT := justfile_directory()

# Build the SDK (compile check over forgejo/ and forgejo/models).
# The Go module lives in forgejo/ — all go commands must run there (repo
# root has no go.mod); GOWORK=off keeps dev workspaces out (AGENTS.md).
#
# Build the SDK (compile check over forgejo/ and forgejo/models).
build:
    @cd {{ ROOT }}/forgejo && GOWORK=off go build ./...

alias default := build

# go vet over the forgejo module.
vet:
    @cd {{ ROOT }}/forgejo && GOWORK=off go vet ./...

# Remove test artifacts and the go build cache.
clean:
    @cd {{ ROOT }} && rm -rf test test-cache
    @cd {{ ROOT }}/forgejo && GOWORK=off go clean -i ./...

# gofumpt (-extra) over the forgejo module (write mode).
fmt:
    @cd {{ ROOT }}/forgejo && GOWORK=off go run mvdan.cc/gofumpt@v0.7.0 -extra -w .

# Run benchmarks (skipping all tests, 10s per bench).
bench:
    @cd {{ ROOT }} && GOWORK=off sh -c 'cd forgejo && go test -run=XXXXXX -benchtime=10s -bench=.'

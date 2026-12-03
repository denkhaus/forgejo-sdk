# Go module — build, vet and static-analysis targets for the Go codebase.
# The full test suite (which needs a live test instance) lives in the
# forgejo module.
#
# Module recipes run with cwd = this module's directory (just/); each recipe
# `cd`s to justfile_directory() first. See the root justfile header for the
# recipe-doc convention.

ROOT := justfile_directory()

# Build the SDK (compile check over forgejo/ and forgejo/models).
default:
    @cd {{ ROOT }} && GOWORK=off go build ./...

# go vet over the forgejo module.
vet:
    @cd {{ ROOT }} && GOWORK=off go vet ./...

# Remove test artifacts and the go build cache.
clean:
    @cd {{ ROOT }} && rm -rf test test-cache
    @cd {{ ROOT }} && GOWORK=off go clean -i ./...

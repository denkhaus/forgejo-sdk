# Forgejo module — lifecycle of the local Forgejo test instance and the full
# SDK test suite. The suite boots a local forgejo (release pinned in
# scripts/test_instance.nu), waits for readiness, runs the Go tests against
# it, and always stops the instance afterwards.
#
# Module recipes run with cwd = this module's directory (just/); each recipe
# `cd`s to justfile_directory() first. See the root justfile header for the
# recipe-doc convention.

ROOT := justfile_directory()

# Full test suite against a fresh local Forgejo instance (instance always stopped).
default:
    @cd {{ ROOT }} && nu scripts/run_tests.nu

# Start the local Forgejo test instance (download cached in test-cache/).
up:
    @cd {{ ROOT }} && nu scripts/test_instance.nu start

# Stop the local Forgejo test instance.
down:
    @cd {{ ROOT }} && nu scripts/test_instance.nu stop

# Run the Go test suite against an ALREADY RUNNING instance (no lifecycle).
test:
    @cd {{ ROOT }} && GOWORK=off sh -c 'cd forgejo && go test -race -cover -coverprofile coverage.out'

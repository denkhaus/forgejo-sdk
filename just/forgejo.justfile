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
# Same env exports as scripts/run_tests.nu — the tests read them with no
# fallback (forgejo/main_test.go).
test:
    @cd {{ ROOT }} && GOWORK=off FORGEJO_SDK_TEST_URL=http://localhost:3000 FORGEJO_SDK_TEST_USERNAME=test01 FORGEJO_SDK_TEST_PASSWORD=test01 sh -c 'cd forgejo && go test -race -cover -coverprofile coverage.out'

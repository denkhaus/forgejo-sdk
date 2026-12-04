#!/usr/bin/env nu
# Full SDK test suite against a fresh local Forgejo instance (nu port of the
# former Makefile `test` target):
#   stop instance -> start instance -> wait for readiness -> go test -> stop.
# The instance is stopped in every path, including test failures.

# Run a nu script via `mise exec -- nu` when mise is on PATH (local dev —
# pins the nu version, see the stale-ubi-nu gotcha), else via the plain nu
# on PATH (CI: the runner PATH carries only the mise SHIMS — `mise` itself
# is not resolvable there, but the shim nu IS the mise-pinned version).
def run-nu-script [script: string, ...args: string] {
    if (which mise | is-empty) {
        ^nu $script ...$args
    } else {
        mise exec -- nu $script ...$args
    }
}

def ready [] {
    # `complete` does NOT catch nushell built-in errors: a refused
    # connection raises a hard io error that would abort the whole poll
    # loop — wrap in try/catch and treat any failure as not-ready.
    let body = (try { http get http://localhost:3000/api/v1/version } catch { '' })
    ($body | is-not-empty)
}

def main [] {
    $env.GOWORK = 'off'  # the SDK is self-contained — never inherit the dev workspace
    run-nu-script scripts/test_instance.nu stop
    run-nu-script scripts/test_instance.nu start

    mut ready = false
    for i in 1..30 {
        if $ready { break }
        $ready = (ready)
        if not $ready { sleep 1sec }
    }
    if not $ready {
        print -e 'instance did not become ready within 30s'
        run-nu-script scripts/test_instance.nu stop
        exit 1
    }

    # Test credentials — must match the admin user test_instance.nu creates
    # (test01/test01 on localhost:3000). The Go tests read these env vars
    # with no fallback (forgejo/main_test.go); without them every test
    # fails instantly with "unsupported protocol scheme".
    $env.FORGEJO_SDK_TEST_URL = ($env.FORGEJO_SDK_TEST_URL? | default 'http://localhost:3000')
    $env.FORGEJO_SDK_TEST_USERNAME = ($env.FORGEJO_SDK_TEST_USERNAME? | default 'test01')
    $env.FORGEJO_SDK_TEST_PASSWORD = ($env.FORGEJO_SDK_TEST_PASSWORD? | default 'test01')

    # run the suite from the module directory; verbose output STREAMS into
    # test/test-output.log so progress (and the exact test a stall sits in)
    # stays visible while the suite runs — for CI log scraping too.
    # -timeout 20m: on a hang go panics with a full goroutine dump naming
    # the stuck test instead of blocking forever.
    cd forgejo
    go test -race -cover -v -timeout 20m -coverprofile coverage.out out+err> ../test/test-output.log
    let code = $env.LAST_EXIT_CODE
    cd ..
    run-nu-script scripts/test_instance.nu stop
    if ($code != 0) {
        # NOTE: relative to the repo root — we already `cd ..` above
        print (open --raw test/test-output.log | lines | last 40 | str join (char newline))
        exit $code
    }
    print (open --raw test/test-output.log | lines | last 10 | str join (char newline))
}

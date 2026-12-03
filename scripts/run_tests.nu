#!/usr/bin/env nu
# Full SDK test suite against a fresh local Forgejo instance (nu port of the
# former Makefile `test` target):
#   stop instance -> start instance -> wait for readiness -> go test -> stop.
# The instance is stopped in every path, including test failures.

def ready [] {
    let res = (http get http://localhost:3000/api/v1/version | complete)
    ($res.exit_code == 0) and ($res.stdout | is-not-empty)
}

def main [] {
    $env.GOWORK = 'off'  # the SDK is self-contained — never inherit the dev workspace
    mise exec -- nu scripts/test_instance.nu stop
    mise exec -- nu scripts/test_instance.nu start

    mut ready = false
    for i in 1..30 {
        if $ready { break }
        $ready = (ready)
        if not $ready { sleep 1sec }
    }
    if not $ready {
        print -e 'instance did not become ready within 30s'
        nu scripts/test_instance.nu stop
        exit 1
    }

    # run the suite from the module directory; keep the result while the
    # instance is shut down, then propagate it. Full output lands in
    # test/test-output.log for CI log scraping.
    cd forgejo
    let res = (go test -race -cover -coverprofile coverage.out | complete)
    $res.stdout | save -f ../test/test-output.log
    cd ..
    mise exec -- nu scripts/test_instance.nu stop
    if ($res.exit_code != 0) {
        print ($res.stdout | lines | last 40 | str join (char newline))
        exit ($res.exit_code)
    }
    print ($res.stdout | lines | last 10 | str join (char newline))
}

#!/usr/bin/env nu
# Control the ephemeral Forgejo test instance used by the SDK test suite
# (nu port of the former Makefile test-instance-start/stop targets).
#
#   nu scripts/test_instance.nu start   # boot a local forgejo on localhost:3000
#   nu scripts/test_instance.nu stop    # kill it
#
# The instance is fully local: SQLite storage under test/data, SSH disabled,
# admin user test01/test01 (token printed on first creation).

# Forgejo release the instance runs — keep aligned with the swagger.v1.json
# the models are generated from.
const forgejo_version = '17.0.2'
const download_base = $'https://codeberg.org/forgejo/forgejo/releases/download/v($forgejo_version)'

def stop-instance [] {
    let pid_file = (work-dir | path join 'forgejo.pid')
    if ($pid_file | path exists) {
        let pid = (open --raw $pid_file | str trim)
        try { ^kill $pid }
        rm -f $pid_file
        print $"instance stopped \(pid ($pid)\)"
    } else {
        print 'no pid file — nothing to stop'
    }
}

def start-instance [] {
    stop-instance
    # kill any orphaned server a previous run may have left behind
    # (the [ ] bracket keeps this script's own cmdline from self-matching)
    try { ^pkill -f 'forgejo-main[ ]web' }
    let work = (work-dir)
    rm -rf $work
    mkdir ($work | path join 'conf') ($work | path join 'data') 'test-cache'

    let root = ($env.PWD)
    # download once, reuse across runs (test-cache is gitignored). The binary
    # is then COPIED into test/ — forgejo derives its default work path from
    # the binary location, and test-cache must stay a pristine download cache.
    let arch = if ((uname | get machine) in ['x86_64' 'amd64']) { 'amd64' } else { 'arm64' }
    let cached = ($root | path join 'test-cache' 'forgejo-main')
    if (not ($cached | path exists)) {
        let url = $'($download_base)/forgejo-($forgejo_version)-linux-($arch)'
        print $"downloading ($url) ..."
        http get $url | save -f $cached
    }
    let bin = ($root | path join $work 'forgejo-main')
    cp $cached $bin
    chmod +x $bin

    let conf = ($root | path join $work 'conf' 'app.ini')
    [
        'I_AM_BEING_UNSAFE_RUNNING_AS_ROOT = true'
        $"WORK_PATH = ($root | path join $work)"
        '[security]'
        'INTERNAL_TOKEN = *********************************************************************************************************'
        'INSTALL_LOCK   = true'
        'SECRET_KEY     = 2crAW4UANgvLipDS6U5obRcFosjSJHQANll6MNfX7P0G3se3fKcCwwK3szPyGcbo'
        'PASSWORD_COMPLEXITY = off'
        '[database]'
        'DB_TYPE = sqlite3'
        $"ROOT = ($root | path join $work data)"
        '[server]'
        'ROOT_URL = http://localhost:3000'
        'DISABLE_SSH = true'
        '[quota]'
        'ENABLED = true'
    ] | str join (char newline) | save -f $conf

    # migrate the schema, create the admin user with an access token
    ^$bin migrate -c $conf
    ^$bin admin user create --username=test01 --password=test01 --email=test01@forgejo.org --admin=true --must-change-password=false --access-token -c $conf

    # boot the web server DETACHED from this script's lifetime. A nushell
    # `&` job must NOT be used here: nushell's job tracking blocks the
    # script until a backgrounded `exec`-child exits — for a server that
    # means forever (repro'd: parent never returns; hang, not slowness).
    # sh + nohup sidesteps nushell job control entirely: sh exits right
    # after backgrounding, the server reparents to init, stdio goes to the
    # log file. The pid below is found by ps (the nohup'd child IS the
    # server binary).
    let log = ($root | path join $work 'forgejo.log')
    ^sh -c $'nohup ($bin) web -c ($conf) >> ($log) 2>&1 &'
    # poll for the server process — the wrapper needs a moment to exec
    mut pid = 0
    for i in 1..20 {
        let found = (ps | where name =~ 'forgejo-main' | get pid? | first | default 0)
        if ($found != 0) {
            $pid = $found
            break
        }
        sleep 500ms
    }
    if ($pid == 0) {
        print -e 'server process not found after 10s — check (test/forgejo.log)'
        exit 1
    }
    $pid | save -f ($root | path join $work 'forgejo.pid')
    print $"instance starting \(pid ($pid)\) — poll http://localhost:3000/api/v1/version for readiness, log: ($log)"
}

def work-dir [] { 'test' }

def main [cmd: string = 'start'] {
    match $cmd {
        'start' => (start-instance)
        'stop' => (stop-instance)
        _ => { print -e $"unknown command '($cmd)' — use start or stop"; exit 2 }
    }
}

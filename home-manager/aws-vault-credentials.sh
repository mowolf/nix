#!/bin/sh
# credential_process for all aws-vault profiles.
# ib-dev: keychain aws-vault-dev, no prompt (except once after an aws-vault rebuild, see readme.md).
# ib-prod, ib-exporter: Touch ID by default. With IB_VAULT_PASSWORD=1 (see `git pushpw`) or over SSH: unlock
# the keychain with its password on the terminal first, for remote sessions where macOS dialogs are unreachable
# (aws-vault itself would let macOS show a GUI unlock dialog). stdin/stdout/stderr of the
# prompts go to /dev/tty because git/botocore pipe them, and stdout must stay clean JSON.
#
# Every call is logged to ~/Library/Logs/aws-vault-credentials.log with the calling process chain.
# `touch ~/.aws/vault-debug` also appends aws-vault's --debug output (keychain lookups, STS calls).
profile="$1"
# Prod sessions are short-lived: a session leaked while the keychain is unlocked expires quickly.
# Above botocore's 15 min refresh window, see "Expiration" below.
duration=30m
vault=/run/current-system/sw/bin/aws-vault
keychain="$HOME/Library/Keychains/aws-vault.keychain-db"
log="$HOME/Library/Logs/aws-vault-credentials.log"

# Parent processes up to launchd, e.g. "git-remote-codecommit < git < fish < Ghostty".
callers() {
    pid=$PPID
    out=
    while [ "${pid:-1}" -gt 1 ]; do
        name=$(ps -o comm= -p "$pid") || break
        out="$out${out:+ < }${name##*/}"
        pid=$(ps -o ppid= -p "$pid" | tr -d ' ')
    done
    printf '%s' "$out"
}

# Same chain, one full command line per process (shows e.g. which git subcommand started the helper).
caller_args() {
    pid=$PPID
    while [ "${pid:-1}" -gt 1 ]; do
        printf '\n      %s: %s' "$pid" "$(ps -o args= -p "$pid" | cut -c1-200)"
        pid=$(ps -o ppid= -p "$pid" | tr -d ' ')
    done
}

debug=
debugerr=/dev/stderr
if [ -e "$HOME/.aws/vault-debug" ]; then
    debug=--debug
    debugerr="$log"
fi

start=$(date +%s)
cwd=$(pwd)
mode=touchid
if [ "$profile" = ib-dev ]; then
    mode=dev
    creds=$("$vault" export $debug --keychain=aws-vault-dev --format=json "$profile" 2>>"$debugerr")
elif [ -n "$IB_VAULT_PASSWORD" ] || [ -n "$SSH_CONNECTION" ]; then
    mode=password
    creds=$(/usr/bin/security unlock-keychain "$keychain" </dev/tty >/dev/tty 2>/dev/tty &&
        "$vault" export --no-biometrics --prompt=terminal --duration="$duration" --format=json "$profile" </dev/tty 2>/dev/tty)
else
    creds=$("$vault" export $debug --biometrics --duration="$duration" --format=json "$profile" 2>>"$debugerr")
fi
status=$?

# botocore refreshes credentials expiring within 15 min on every access, so a session in its last 15 min
# made one git-remote-codecommit run call this script ~5 times (5 Touch ID prompts). Then drop "Expiration":
# botocore keeps the credentials static for the process. Otherwise keep it, so long commands refresh normally.
expiration=kept
if [ "$status" -eq 0 ]; then
    creds=$(printf '%s' "$creds" | tr -d '\n')
    # e.g. "Expiration": "2026-12-16T11:55:03Z"; unparsable counts as expiring
    expires=$(date -j -u -f '%Y-%m-%dT%H:%M:%S' \
        "$(printf '%s' "$creds" | sed -nE 's/.*"Expiration":[[:space:]]*"([^"]*)Z".*/\1/p')" +%s 2>/dev/null) || expires=0
    if [ "$expires" -lt $(($(date +%s) + 16 * 60)) ]; then
        expiration=dropped
        creds=$(printf '%s' "$creds" |
            sed -E 's/,[[:space:]]*"Expiration":[[:space:]]*"[^"]*"//; s/"Expiration":[[:space:]]*"[^"]*",?//')
    fi
    printf '%s' "$creds"
fi

printf '%s %s mode=%s exit=%s expiration=%s %ss pid=%s cwd=%s\n    callers: %s\n    chain:%s\n' \
    "$(date '+%F %T')" "$profile" "$mode" "$status" "$expiration" "$(($(date +%s) - start))" "$$" "$cwd" \
    "$(callers)" "$(caller_args)" >>"$log"
exit "$status"

#!/bin/sh
# credential_process for the keychain-protected profiles (ib-prod, ib-exporter).
# Default: Touch ID. With IB_VAULT_PASSWORD=1 (see `git pushpw`) or over SSH: unlock the keychain
# with its password on the terminal first, for remote sessions where macOS dialogs are unreachable
# (aws-vault itself would let macOS show a GUI unlock dialog). stdin/stdout/stderr of the
# prompts go to /dev/tty because git/botocore pipe them, and stdout must stay clean JSON.
profile="$1"
# Prod sessions are short-lived (STS minimum): a session leaked while the keychain is unlocked expires quickly.
duration=15m
vault=/run/current-system/sw/bin/aws-vault
keychain="$HOME/Library/Keychains/aws-vault.keychain-db"

if [ -n "$IB_VAULT_PASSWORD" ] || [ -n "$SSH_CONNECTION" ]; then
    /usr/bin/security unlock-keychain "$keychain" </dev/tty >/dev/tty 2>/dev/tty || exit 1
    exec "$vault" export --no-biometrics --prompt=terminal --duration="$duration" --format=json "$profile" </dev/tty 2>/dev/tty
fi

exec "$vault" export --biometrics --duration="$duration" --format=json "$profile"

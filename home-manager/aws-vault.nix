# AWS credentials via aws-vault and git over CodeCommit. See "AWS / aws-vault" in readme.md.
{ lib, ... }:
let
  codecommit = "codecommit::eu-central-1://";
  credentials = "/Users/Mo/.aws/bin/aws-vault-credentials";
in
{
  home.file.".aws/bin/aws-vault-credentials" = {
    source = ./aws-vault-credentials.sh;
    executable = true;
  };

  # Only profiles, no keys: those live in the keychains.
  home.file.".aws/config".text = ''
    # Managed by home-manager (~/.config/nix/home-manager/aws-vault.nix), edits here are overwritten.
    # Keys live in the macOS keychains "aws-vault" (prod, Touch ID) and "aws-vault-dev" (dev, no prompt).

    [profile ib-prod]
    region = eu-central-1
    output = json
    credential_process = ${credentials} ib-prod

    [profile ib-exporter]
    region = eu-central-1
    output = json
    credential_process = ${credentials} ib-exporter

    [profile ib-dev]
    region = eu-central-1
    output = json
    credential_process = ${credentials} ib-dev

    [default]
    region = eu-central-1
    output = json
  '';

  programs.git.settings = {
    # Fetch/pull with the read-only dev user (no prompt), push with prod (Touch ID).
    # Applies to every repo cloned as codecommit::eu-central-1://ib-prod@<repo>.
    url."${codecommit}ib-dev@".insteadOf = "${codecommit}ib-prod@";
    url."${codecommit}ib-prod@".pushInsteadOf = "${codecommit}ib-prod@";
    # Push with the keychain password on the terminal instead of Touch ID (remote sessions).
    alias.pushpw = "!IB_VAULT_PASSWORD=1 git push";
  };

  # Prod keychain locks 10s after unlock and on sleep; dev keychain never locks.
  # Changing the settings of the (locked) prod keychain asks for its password, so only do it when
  # they change: the stamp remembers what was applied last.
  home.activation.awsVaultKeychains = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    keychains="$HOME/Library/Keychains"
    prodSettings="-l -u -t 10"
    stamp="$HOME/.aws/.keychain-settings-applied"
    if [ -f "$keychains/aws-vault.keychain-db" ] && [ "$(cat "$stamp" 2>/dev/null)" != "$prodSettings" ]; then
      run /usr/bin/security set-keychain-settings $prodSettings "$keychains/aws-vault.keychain-db" &&
        run sh -c 'printf "%s" "$1" > "$2"' _ "$prodSettings" "$stamp"
    fi
    if [ -f "$keychains/aws-vault-dev.keychain-db" ]; then
      run /usr/bin/security set-keychain-settings "$keychains/aws-vault-dev.keychain-db"
    fi
  '';
}

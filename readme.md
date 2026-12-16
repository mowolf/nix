make update   # updates flake.lock inputs
make check    # validates the configuration
make rebuild  # applies nix-darwin and Homebrew declarations

!! To Update run `make rebuild`

Nix OS
  Deinstallation:
https://nix.dev/manual/nix/2.25/installation/uninstall.html

Installation
 1. Install Lyx
https://lix.systems/install/
 2. Install nix-davin
nix run nix-darwin -- switch --flake ~/.config/nix
 3. Set this as your terminal:
/run/current-system/sw/bin/fish

4. Navigate to `.config/nix` and download nix configs from the GitHub repo https://github.com/mowolf/nix
 Run the commands
   cd home-manager
   home-manager init  cd .. make build make Mo


Tipps
 Always restart terminal when something does not work

Save NixStore password, if keychain gets corruptt...

SSA Cert issues
sudo rm /etc/ssl/certs/ca-certificates.crt
sudo ln -s /nix/var/nix/profiles/default/etc/ssl/certs/ca-bundle.crt /etc/ssl/certs/ca-certificates.crt   # nix
installed with lix: https://lix.systems/install/
source/build system
```fish
nix run nix-darwin -- switch --flake ~/.config/nix-darwin
```
update system:
```fish
nix flake update
```
## homemanager
damit kann man alles an user settings einstellen
[Appendix A. Home Manager Configuration Options](https://nix-community.github.io/home-manager/options.xhtml)

## fish not working
https://github.com/LnL7/nix-darwin/issues/122#issuecomment-1782971499
das war in conf.d ordner in der brew installation, wo ichs deinstaliert hab:
```fish
# Nix

if test -e '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.fish'

. '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.fish'

end

# End Nix
```

es kann gut sein, dass fish nicht als shell auftaucht (weil das sudo braucht und somit home manager nicht machen kann).

```shell
cat /etc/shells
```

dann muss mans halt selber hinzufügen;
iterm aktualisiert nicht so schnell, muss eventuell neugestartet werden

## Garbage collection
```shell
# löscht zeug vom nix stuff
sudo nix-collect-garbage --delete-older-than 60d
# ohne sudo dann von home manager

# optimiert stuff in den derivatives und erstellt hardlinks, dann existieren files wirklich nur einmal
nix-store --optimise
```
## links von miguel
https://xyno.space/post/nix-darwin-introduction
https://github.com/LnL7/nix-darwin
https://noghartt.dev/blog/set-up-nix-on-macos-using-flakes-nix-darwin-and-home-manager/
https://xyno.space/post/nix-darwin-introduction
https://github.com/kivikakk/vyxos
https://kirarin.hootr.club/git/steinuil/flakes
https://git.sr.ht/~fd/nix-configs
https://github.com/thornycrackers/nix-config
https://github.com/shazow/nixfiles
https://www.youtube.com/watch?v=ARjAsEJ9WVY
https://iterm2.com/documentation-dynamic-profiles.html
https://github.com/MatthiasBenaets/nix-config/blob/master/darwin/default.nix
https://daiderd.com/nix-darwin/manual/index.html#opt-fonts.packages
https://github.com/ironicbadger/nix-config
https://macos-defaults.com/
https://github.com/ironicbadger/nix-config/blob/80f5fec36fcda7ded0601f07ac3efd60c0688768/hosts/common/darwin-common.nix#L253
https://iterm2.com/documentation/2.1/documentation-hidden-settings.html
https://www.youtube.com/live/VkkUzggJejo?si=6FZTpWb6auaeftPF
https://ianthehenry.com/posts/how-to-learn-nix/introduction/

multi user setup:
https://github.com/Misterio77/nix-starter-configs/blob/cd2634edb7742a5b4bbf6520a2403c22be7013c6/standard/flake.nix#L67

# auto completions in flakes
Wenn nicht installier, suche flake wo steht wie die autocompletions installiert werden. Suche Definition von wo der bash command definiert wird und entweder das direkt kopieren ode rüber Inputs reinladen 

## AWS / aws-vault
Config: `home-manager/aws-vault.nix` (writes `~/.aws/config`, the credential script, git rules, keychain lock settings).
No keys in `~/.aws/credentials` -- aws-vault keeps them in two macOS keychains:

| Profile | Keychain | Prompt | Used for |
|---|---|---|---|
| `ib-prod`, `ib-exporter` | `aws-vault` (locks after 10s + on sleep) | Touch ID every time, 30 min sessions | prod access, git push |
| `ib-dev` (IAM user `LocalDeveloper`) | `aws-vault-dev` (never locks) | none | dev access, git fetch/pull |

Use a profile: `aws --profile ib-prod ...` or `aws-vault exec ib-prod -- <cmd>`.

### Git over CodeCommit
Clone as `codecommit::eu-central-1://ib-prod@<repo>`. Global git rules rewrite that to
`ib-dev@` for fetch/pull (no prompt, also in PhpStorm) and keep `ib-prod@` for push (Touch ID).
Check with `git remote -v`.
Don't set a separate push URL (`git remote set-url --push`): `insteadOf` rewrites it to `ib-dev@` too,
and pushes then fail with 403.

Remote session (Tailscale/screen sharing/SSH), Touch ID unreachable:
```fish
git pushpw   # = git push, but asks the aws-vault keychain password in the terminal
```
Over SSH every prod access asks the password automatically (`SSH_CONNECTION`).

### Who asks for credentials
Every credential request (all profiles) is logged with its calling process chain:
```fish
tail -40 ~/Library/Logs/aws-vault-credentials.log
touch ~/.aws/vault-debug   # also log aws-vault --debug (keychain lookups); rm to stop
```
botocore refreshes credentials expiring within 15 min on every access: a session in its last 15 min made
one push ask Touch ID ~5 times. So the credential script drops `Expiration` from its output when less than
16 min are left (log: `expiration=dropped`); a command running past that expiry then fails instead of refreshing.

### Keychain asks for its password after an update
Nix builds aws-vault ad-hoc signed, so each rebuild (`make update`) is a "new app" to the keychain items
and macOS asks once for the keychain password: enter it and click "Immer erlauben". PhpStorm's background
`git ls-remote` can open 2-3 of these dialogs at once; answer one, cancel the rest. Unanswered ones just
fail that background fetch. The Zugriff tab in Keychain Access does not help (macOS also checks the signer).

### Keys
```fish
aws-vault add ib-prod                            # prod keys -> keychain aws-vault
aws-vault add --keychain aws-vault-dev ib-dev    # dev keys  -> keychain aws-vault-dev
aws-vault list                                   # what is stored (prod keychain)
aws-vault list --keychain aws-vault-dev
```
Touch ID only releases the vault password stored in the login keychain (see below): the real protection
of the prod keys is the keychain password + the 10s lock. Prod sessions last 30 min, so one
obtained in that window expires quickly. Never add a prod profile without it.

### Keychain password
```fish
security set-keychain-password ~/Library/Keychains/aws-vault.keychain-db   # asks old + new
security lock-keychain ~/Library/Keychains/aws-vault.keychain-db           # lock now
```
Use a real passphrase (e.g. 4-5 random words): a copied keychain file (backup, malware) can be
brute-forced offline, so a short password does not protect the prod keys.

For Touch ID, aws-vault keeps a copy of this password in the login keychain
(account `cc.byteness.aws-vault.biometrics`). After changing the password, replace that copy,
otherwise every prod use fails with "failed to unlock keychain":
```fish
security delete-generic-password -s aws-vault -a cc.byteness.aws-vault.biometrics ~/Library/Keychains/login.keychain-db
aws-vault list --biometrics   # in a terminal: Touch ID, then asks the new password once and stores it
```
Run the second command in a real terminal: inside `git push`/PhpStorm there is no tty to ask on.

# Verification

From the Dotfiles repo root, run `sh tests/verify.sh`. It needs chezmoi, Zsh,
Bash, Git, jq and a working pseudo-terminal for the shell integration test.
Starship is parsed if available. A Dari checkout is not needed.

The gate checks the managed file inventory on Linux and macOS, renders
configs from an isolated source into disposable homes, and exercises the
keychain helpers and shell integrations with test implementations. It
checks first-adoption protection for Git configuration and verifies that
skills, unmanaged agent settings, and mise settings stay untouched. The gate
needs no downloads, package installs, or access to the real keychain.
Agent fixtures verify that non-Pi harness files remain untouched and that
Pi's instructions include local supplements and resolve provider links into
the selected source. A mock Pi CLI checks Terminal UI's independent default,
opt-out, registration guard, and one-time install.

Pi extension code is maintained and tested outside Dotfiles.
For recovery tooling, run `bash scripts/test-home-recovery.sh` with Bash, Git,
jq, and restic 0.20.0 or later. The rehearsal uses only local disposable data.

`sh tests/software-packages.sh` renders the package hook, checks that it is
visible in the native preview by default, and exercises the install commands with mock
package managers. It checks distro selection when several managers are on
PATH, installed and unavailable packages, DNF4 and DNF5 query output,
Rex package collisions, failed catalog queries, native
transactions, Arch build order and prompt handling, architecture selection, the
Homebrew casks and tap, and the file-only setting.
A script-only apply in a disposable fixture checks that chezmoi skips an
unchanged hook and reruns after a manifest change.

## Privacy checks

Run `gitleaks git --staged --config .gitleaks.toml --redact=100` before
committing, or enable the tracked hook as described in
[Contributing](contributing.md). Run `sh tests/privacy.sh` to exercise the
real scanner and hook in a disposable Git repository. Run
`sh scripts/check-privacy.sh` in a complete checkout to scan the committed
tree and all commits reachable from HEAD. This full-history check is for the
reviewed public history, not old private refs.

[Dotfiles CI](../.github/workflows/verify.yml) runs the source gate and the
workstation recovery fixture on Linux and macOS. The separate Privacy checks
job scans the committed tree and the commits introduced by a push or PR,
including findings removed in a later commit. Custom rules supplement the
built-in secret detectors. Keep exceptions narrow and document why any
exception is safe. Review host details, private links, and GitHub metadata
before publishing; automation cannot certify that content is public-safe.
Required checks can block merging, not undo disclosure from a public push.

After an approved live apply, use `chezmoi verify` on the applied paths and
check the receiving application.

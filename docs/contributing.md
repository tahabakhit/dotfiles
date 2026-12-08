# Contributing

| Path | Contents |
| --- | --- |
| `dot_*`, `private_dot_*` | Managed home configuration |
| `.chezmoiignore`, `.chezmoidata/` | Source exclusions and shared palette |
| `.chezmoitemplates/` | Shared renderers for platform package selection |
| `packages/` | Native package manifests, PKGBUILDs and pinned AUR recipes for the installation hook |
| `.chezmoiscripts/` | Package hook, Pi Terminal UI, pinned CLI tools, and macOS defaults, app prefs and VS Code extensions |
| `agents/` | Instruction sources, native client setup, Pi packages, and local services |
| `systems/hosts/` | Workstation-specific runbooks and assets |
| `scripts/` | Workstation recovery tooling |
| `tests/` | Source-only verification |
| `Library/` | macOS-only targets under `~/Library/Application Support` (VS Code, Ghostty, app configs) |
| `macos/` | macOS app preference plists and the VS Code extension list, read by scripts |
| `.githooks/`, `.gitleaks.toml` | Opt-in staged scan and shared privacy policy |
| `docs/` | Setup, configuration and maintenance guides |
| `notes/` | Gitignored local notes |

Edit the development checkout, then pull separately in each deployment
checkout. Use native chezmoi names for target permissions. `private_` sets
permissions. Credentials and unmanaged state stay in the machine's own files.

Keep current behavior and usage in the [topic docs](README.md). Use Git
history for earlier revisions.

Run `sh tests/verify.sh` and scan staged changes before committing. With
Gitleaks on PATH, opt in to the versioned pre-commit hook in the development
clone:

```sh
git config --show-origin --get core.hooksPath
# If no hooks path is configured and .git/hooks/pre-commit has no active hook:
git config --local core.hooksPath .githooks
```

If the clone already uses a hook, keep it and call `.githooks/pre-commit`
from the existing hook instead. This setting affects worktrees sharing the
clone's config. Without the hook, run
`gitleaks git --staged --config .gitleaks.toml --redact=100` manually.
See [privacy checks](verification.md#privacy-checks) for CI coverage.

## Moving from the original private history

The public repository starts from a reviewed snapshot. It does not share
history with the original. Keep old clones private, including uncommitted
and ignored files, and clone the public repository into a separate directory.
Recover unpublished work by reviewing and applying individual changes to
the new clone. Do not push old branches or tags, or merge the two histories.

If an old clone is also a chezmoi source, leave it in place until you approve
a separate source switch. See [cut over an existing host](setup.md#cut-over-an-existing-host)
for the source and preview checks. Changing repository visibility or
recloning does not require applying Dotfiles.

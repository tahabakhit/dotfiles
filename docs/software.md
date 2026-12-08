# Software

Install Git and [chezmoi](https://www.chezmoi.io/install/), then
[initialize the source](setup.md#set-up-a-new-computer).

## Install the tools

A full apply enables the native OS package hook by default. It runs before
configuration on the first apply and when the rendered hook changes. Set
`softwareSetup = false` under `[data]` in `chezmoi edit-config` to skip it
without affecting Pi Terminal UI. See the
[README inventory](../README.md#software-installed) for platform package names.

| Platform | Package manager and manifest |
| --- | --- |
| macOS | Homebrew must be on PATH. The [Brewfile](../packages/Brewfile) includes formulae and casks. |
| Arch family | pacman reads the [common list](../packages/linux.txt) and [Arch names](../packages/linux-arch.txt). |
| Debian and Ubuntu | APT reads the [common list](../packages/linux.txt) and [APT names](../packages/linux-apt.txt). |
| Mutable Fedora and RHEL | DNF reads the [common list](../packages/linux.txt) and [DNF names](../packages/linux-dnf.txt). |

Node.js is used by Promptfoo and Repomix. For skill installation and any
skill-specific prerequisites, see the [skills guide](../agents/docs/how-to/skills.md).

Linux installs missing packages from enabled repositories first. On Arch,
the hook can build the packages listed below. Any remaining names are
reported in the hook output. Transaction prompts and package indexes remain
under the normal package-manager workflow. On unsupported Linux distributions
or OSTree systems, chezmoi applies the files.

Ghostty, Starship, Yazi and GitHub CLI are part of the package list. The Ghostty
cask requires macOS 13 or later. Linux availability varies by distribution.
On Apple silicon the hook installs `cass` from the upstream Homebrew tap,
which is run by the `cass` author. The Brewfile trusts only the `cass`
formula from that tap (`trusted: { formulae: ["cass"] }`), so no manual
`brew trust` step is needed and other formulae in the tap stay untrusted.
It installs the current release; `brew upgrade` updates it.
[Homebrew formula trust](https://docs.brew.sh/Tap-Trust)
Intel macOS has no formula in that tap. On APT and DNF, the complete tool
list depends on packages published in the enabled repositories. Mise is
installed as a tool. Its upstream project provides APT and DNF repository
instructions for systems where native packages are absent.
[Ghostty packages](https://ghostty.org/docs/install/binary) · [cass tap](https://github.com/Dicklesworthstone/homebrew-tap) · [Mise packages](https://mise.jdx.dev/installing-mise.html)

Rex is included as software from Superlogical's enabled Linux repositories.
On APT, the selected version must come from Superlogical. On DNF, the hook
selects the latest vendor package for the host architecture. Both keep an
installed distro Perl Rex package. The Linux vendor package provides the
server and CLI, with service activation handled separately. Run `rex version`
to confirm the Superlogical CLI. Superlogical distributes the macOS app
through its beta download.
[Rex installation](https://www.superlogical.com/rex/docs/installation) · [Linux packages](https://www.superlogical.com/rex/docs/linux/installation)

### Arch packages built on demand

When pacman lacks a package, install paru before running the hook. The hook
uses `paru -Bi .` as the current user in a temporary directory containing
the reviewed recipe. Paru delegates package installation to pacman. The hook installs `base-devel` if a
build needs it. A build failure leaves the hook pending for a retry.
The hook uses normal sudo credential caching for the package transactions.
Pacman still asks for transaction confirmation, and the system sudo policy
determines when it needs a password again. [Paru command reference](https://github.com/Morganamilo/paru#examples) · [sudo manual](https://man.archlinux.org/man/sudo.8)

| Tool | Recipe and architecture |
| --- | --- |
| `cass` and `adrs` | Repo-owned PKGBUILDs with checksummed upstream release assets for x86-64 and ARM64 |
| Promptfoo | Pinned AUR recipe for x86-64 |
| Repomix | Pinned AUR recipe with an architecture-independent package declaration |
| `llm` | Pinned AUR recipe and dependency recipes for x86-64 |

The [AUR manifest](../packages/arch/aur.txt) pins the reviewed revisions in
dependency order. The hook prefers enabled pacman repositories for those
dependencies. Existing native packages are reused.

## macOS apps and extra tools

On macOS the [Brewfile](../packages/Brewfile) also installs the apps and
extra CLIs used on every Mac: 1Password, AltTab, Raycast, VS Code, Obsidian,
Mac Mouse Fix, Handy and others, plus GNU tools, language runtimes, linters
and container tools. Employer-specific tools are not listed; install them
from the repository that needs them. Refresh the file from a machine with
`brew bundle dump --file=packages/Brewfile --taps --formulae --casks --force`,
then remove anything machine- or employer-specific before committing.

VS Code extensions come from `macos/vscode-extensions.txt`, pinned as
`id@version`; a script installs missing ones and never upgrades.

## Pinned CLI tools

After every apply, with `softwareSetup` on, a script installs user-level CLIs
the OS packages do not carry: uv tools (markitdown, trafilatura, copier, ruff,
ty, vcstool), ccstatusline from npm, Claude Code (a pinned version) from its native installer,
and Rex's agent skill. Each tool is pinned, and dependencies resolve only to
releases published before the script's `CUTOFF` date (`uv --exclude-newer`,
`npm --before`). Raise a pin and `CUTOFF` together, on purpose. The script
skips installed tools, never upgrades, and only warns on failure.

## Project tools and local mise settings

Mise is available as a native workstation package. Configure and install
version pins in the project that owns them. Age, SOPS, Gitleaks, and jq
are available as general workstation tools.

Dotfiles does not manage `~/.config/mise/`. Keep machine-specific tool
settings there and project pins in their own repositories.

## Preview and rerun

Review pending scripts with `chezmoi diff --include=scripts`. To run only
this package hook, use `chezmoi apply --include=scripts -- ~/.chezmoiscripts/10-install-packages.sh`.
An unscoped script-only apply can also run the [Pi Terminal UI hook](../agents/docs/how-to/pi-profiles.md#install-the-packages).
For a file-only apply, use `--exclude=scripts`.

After a repository change or to reinstall a removed package, use temporary
state to rerun an unchanged hook while preserving the record of applied files.

```sh
scratch=$(mktemp -d)
chezmoi --persistent-state "$scratch/state" apply --source-path -- \
  "$(chezmoi source-path)/.chezmoiscripts/run_onchange_before_10-install-packages.sh.tmpl"
rm -r "$scratch"
```

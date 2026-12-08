# Configuration

The same source renders on Linux and macOS with no setup prompts. Chezmoi
prefixes determine destination names and permissions. For example,
`private_dot_gitconfig` becomes a private `~/.gitconfig`.

## Pi profile

Pi is the only agent harness Dotfiles configures. After Pi initializes
`~/.pi/agent`, Chezmoi renders `AGENTS.md` there from
`agents/shared/instructions.md` and the Pi profile. It reads any local
`~/.agents/instructions.local.md` and `~/.agents/AGENTS.local.md` supplements
without managing those files or the `~/.agents` directory.

In Pi's agent directory, `CODEX.md`, `CLAUDE.md`, and `agent-guidance.json`
link to `agents/interactive/pi/config/profile/` in the selected source. They
are provider guidance for Pi, not configuration for standalone clients.
Pi owns its settings, package registrations, filters, and session data.
The one-time Terminal UI hook calls Pi's native installer. See [Set up Pi](../agents/docs/how-to/pi-profiles.md).

Other harnesses and their existing files are left alone. Dotfiles does not
install skills; see the [skills guide](../agents/docs/how-to/skills.md).

## Setup options

Set these booleans in the existing `[data]` table with `chezmoi edit-config`.

| Setting | Default | Effect |
| --- | --- | --- |
| `softwareSetup` | `true` | Run the native OS package hook, independent of Pi. Set to `false` to skip OS packages. |
| `piTerminalUI` | `true` | Install Pi Terminal UI from npm once for an initialized default Pi profile, unless an existing terminal UI package is registered. |

See [software](software.md) for the package lists and supported managers.

## Machine-local files

| File | Purpose |
| --- | --- |
| `~/.zshenv.local` | Environment and PATH additions for every Zsh |
| `~/.zshrc.local` | Functions and settings for interactive Zsh |
| `~/.config/ghostty/config.local.ghostty` | Ghostty settings that override `config.ghostty` |
| `~/.config/git/local.gitconfig` | Git identity, credential helper and optional signing |
| `~/.config/gh/hosts.yml` | GitHub CLI's host and authentication state |

The managed `~/.gitconfig` includes the local Git file and sets no default
identity. Set your own name and email in that file. For example:

```sh
mkdir -p ~/.config/git
git config --file ~/.config/git/local.gitconfig user.name "Your Name"
git config --file ~/.config/git/local.gitconfig user.email "you@example.org"
```

Set signing and credential helpers in the same local file if needed. For GitHub
CLI authentication, run `gh auth login` and configure the
`credential.https://github.com.helper` value as `!gh auth git-credential`.
GitHub CLI preferences in this repo cover HTTPS and the `gh co` alias.

## Changing a target

Run `chezmoi source-path -- <target>` and check `chezmoi managed` before
editing. Keep credentials outside the managed source. Check
template changes with the [source gate](verification.md) and target changes
with a native [preview](setup.md).

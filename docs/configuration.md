# Configuration

The same source renders on Linux and macOS. Chezmoi prefixes determine
destination names and permissions. For example, `private_dot_gitconfig.tmpl`
becomes a private `~/.gitconfig`.

## Machine answers

`chezmoi init` asks a few questions once and keeps the answers in that
machine's `~/.config/chezmoi/chezmoi.toml`, never in this repository. Leave an
answer empty to skip the feature. After the template changes, rerun
`chezmoi init`: earlier answers and settings are kept.

| Key | Prompt | Effect when set |
| --- | --- | --- |
| `gitName`, `gitEmail` | `Git name`, `Git email` | `[user]` name and email in `~/.gitconfig` |
| `gitSigningKeyRef` | `1Password signing key reference`: a secret reference to the SSH public key field, such as `op://Vault/Item/public key` | `chezmoi init` reads the key once with `op read` and stores it as `gitSigningKey`. Commits and tags are signed through 1Password's `op-ssh-sign`, and `~/.config/git/allowed_signers` is rendered. Applies never call `op`. Delete `gitSigningKey` and rerun `chezmoi init` to read it again |
| `gitHubHosts` | `Extra GitHub hosts`, space-separated | `gh auth git-credential` becomes the credential helper for each host, in addition to github.com and gist.github.com |
| `worktreeRoot` | `Worktree root folder` (default `~/dev/.worktrees`) | Worktrunk creates worktrees under `<root>/<repo>/<branch>` |
| `opSshAgentKeys` | `1Password SSH agent keys`: entries `Vault` or `Vault/Item`, separated by `;`, in the order to offer them | Renders `~/.config/1Password/ssh/agent.toml`. Without an answer the file is not managed and 1Password keeps its default |
| `apertureUrl` | `Aperture gateway URL`: the gateway's HTTPS address on the tailnet | Registers the gateway's MCP endpoint (`<url>/v1/mcp`) as `aperture` with Pi and Claude Code, whichever is installed, through their own `mcp add` commands. Aperture then supplies shared tools, credentials, memory and skills. Reruns only when the URL changes; other MCP servers are kept |

To answer non-interactively, pass each prompt text with its value:
`chezmoi init --promptString 'Git name=Your Name,Git email=you@example.org'`.
Unanswered prompts stay empty.

## Git

The managed `~/.gitconfig` carries the identity and signing answers, gh
credential helpers, general defaults and aliases. It includes
`~/.config/git/local.gitconfig` last, so anything there wins. Tool- or
employer-specific settings and hooks belong in that local file or in the
repository that needs them, not in this source.

A global config-based hook, `hook.repo-checks`, runs before each
repository's own pre-commit hook. It runs `~/.config/git/pre-commit-checks`,
which does nothing unless the repository opts in with a command in its own
`.git/config`:

```sh
git config --local hooks.preCommitCommand 'sh tests/verify.sh'
```

A cloned repository cannot set this for you; only its local config is read.

Config-based hooks need a recent Git; older versions ignore them silently.
After each apply a script probes `git hook run` and warns if the installed Git
would skip the check. The macOS Brewfile installs a current Git.

## Pi profile

Pi is the only agent harness Dotfiles configures. Chezmoi renders
`~/.pi/agent/AGENTS.md` on every machine from
`agents/shared/instructions.md` and the Pi profile, so Pi starts with the same
global instructions wherever it is installed. Project rules come from each
project's own `AGENTS.md`. It reads any local
`~/.agents/instructions.local.md` and `~/.agents/AGENTS.local.md` supplements
without managing those files or the `~/.agents` directory.

In Pi's agent directory, `CODEX.md`, `CLAUDE.md`, and `agent-guidance.json`
link to `agents/interactive/pi/config/profile/` in the selected source. They
are provider guidance for Pi, not configuration for standalone clients.
Pi owns its settings, authentication, models, MCP servers, package
registrations, filters, and session data. The one exception is the `aperture`
MCP entry that the `apertureUrl` answer adds. The one-time Terminal UI hook calls
Pi's native installer. See [Set up Pi](../agents/docs/how-to/pi-profiles.md).

Other harnesses and their existing files are left alone, apart from Claude
Code's `aperture` MCP entry when `apertureUrl` is set. Dotfiles does not
install skills; see the [skills guide](../agents/docs/how-to/skills.md).

## Setup options

Set these booleans in the existing `[data]` table with `chezmoi edit-config`.
`chezmoi init` keeps them.

| Setting | Default | Effect |
| --- | --- | --- |
| `softwareSetup` | `true` | Run the native OS package hook, independent of Pi. Set to `false` to skip OS packages. |
| `piTerminalUI` | `true` | Install Pi Terminal UI from npm once for an initialized default Pi profile, unless an existing terminal UI package is registered. |

See [software](software.md) for the package lists and supported managers.

## Machine-local files and drop-ins

Other repositories and tools add their setup through these paths instead of
editing managed files. Chezmoi never manages them.

| Path | Purpose |
| --- | --- |
| `~/.config/zsh/env.d/*.zsh` | Environment and PATH drop-ins for every Zsh, sourced in name order |
| `~/.zshenv.local` | Machine-local environment, sourced after `env.d` |
| `~/.config/zsh/conf.d/*.zsh` | Interactive Zsh drop-ins (aliases, functions), sourced in name order |
| `~/.zshrc.local` | Machine-local interactive settings, sourced after `conf.d` |
| `~/.config/ghostty/config.local.ghostty` | Ghostty settings that override `config.ghostty` |
| `~/.config/git/local.gitconfig` | Git settings that override the managed config |
| `~/.config/gh/hosts.yml` | GitHub CLI's host and authentication state |
| `~/.config/rex/projects.tsv` | Rex project list (`label<TAB>path` per line) for the palette's project actions |

## Changing a target

Run `chezmoi source-path -- <target>` and check `chezmoi managed` before
editing. Keep credentials outside the managed source. Check
template changes with the [source gate](verification.md) and target changes
with a native [preview](setup.md).

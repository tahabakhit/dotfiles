# dotfiles

Portable personal configuration for Linux and macOS, managed directly with
chezmoi. Every machine, work or personal, starts from the same source; the
few machine differences come from answers `chezmoi init` asks once. A full
apply can install OS packages, renders the Pi profile (the only agent profile
Dotfiles manages) and provisions Pi Terminal UI once Pi is set up. See the
[new-computer checklist](docs/setup.md) for prerequisites and the first apply,
or the [skills guide](agents/docs/how-to/skills.md) for separate skill setup.

## Software installed

The hook uses Homebrew on macOS, pacman on Arch-family systems, APT on
Debian and Ubuntu, and DNF on mutable Fedora and RHEL systems. Mise is
installed as a regular tool for use in your own projects. On macOS the
Brewfile also installs the apps and extra CLIs used on every Mac; see
[macOS apps and extra tools](docs/software.md#macos-apps-and-extra-tools).

The Linux columns show the exact package names requested from enabled
repositories. The hook installs available packages and lists missing
ones in its output. On Arch, it can also build and install native packages
for `adrs`, `cass`, Promptfoo, Repomix, and `llm` when the configured
repositories lack them. See the [software guide](docs/software.md) for
architecture coverage and sources.

| Tool | macOS (Homebrew) | Arch (pacman) | Debian/Ubuntu (APT) | Fedora/RHEL (DNF) |
| --- | --- | --- | --- | --- |
| `adrs` | `adrs` | `adrs` or local package build | `adrs` | `adrs` |
| `age` | `age` | `age` | `age` | `age` |
| `ast-grep` | `ast-grep` | `ast-grep` | `ast-grep` | `ast-grep` |
| Atuin | `atuin` | `atuin` | `atuin` | `atuin` |
| `bat` | `bat` | `bat` | `bat` (binary may be `batcat`) | `bat` |
| `cass` | `dicklesworthstone/tap/cass` on Apple silicon | `cass` or local package build | `cass` | `cass` |
| Difftastic (`difft`) | `difftastic` | `difftastic` | `difftastic` | `difftastic` |
| `direnv` | `direnv` | `direnv` | `direnv` | `direnv` |
| `fd` | `fd` | `fd` | `fd-find` (binary `fdfind`) | `fd-find` |
| `fzf` | `fzf` | `fzf` | `fzf` | `fzf` |
| Ghostty | `ghostty` cask | `ghostty` | `ghostty` | `ghostty` |
| GitHub CLI | `gh` | `github-cli` | `gh` | `gh` |
| Gitleaks | `gitleaks` | `gitleaks` | `gitleaks` | `gitleaks` |
| `htop` | `htop` | `htop` | `htop` | `htop` |
| `hyperfine` | `hyperfine` | `hyperfine` | `hyperfine` | `hyperfine` |
| JetBrains Mono Nerd Font | `font-jetbrains-mono-nerd-font` cask | `ttf-jetbrains-mono-nerd` | — | — |
| `jq` | `jq` | `jq` | `jq` | `jq` |
| `just` | `just` | `just` | `just` | `just` |
| `llm` | `llm` | `python-llm` or pinned AUR build | `python3-llm` | `python3-llm` |
| `mise` | `mise` | `mise` | `mise` | `mise` |
| Neovim (`nvim`) | `neovim` | `neovim` | `neovim` | `neovim` |
| Node.js (used by Promptfoo and Repomix) | `node` | `nodejs` | `nodejs` | `nodejs` |
| Promptfoo | `promptfoo` | `promptfoo` or pinned AUR build | `promptfoo` | `promptfoo` |
| Repomix | `repomix` | `repomix` or pinned AUR build | `repomix` | `repomix` |
| `restic` | `restic` | `restic` | `restic` | `restic` |
| Rex by Superlogical | Vendor beta download | `rex/rex` from Superlogical's repository | `rex` when Superlogical's version is the candidate | `rex` from Superlogical's repository |
| ripgrep (`rg`) | `ripgrep` | `ripgrep` | `ripgrep` | `ripgrep` |
| ShellCheck | `shellcheck` | `shellcheck` | `shellcheck` | `ShellCheck` |
| SOPS | `sops` | `sops` | `sops` | `sops` |
| Starship | `starship` | `starship` | `starship` | `starship` |
| `tmux` | `tmux` | `tmux` | `tmux` | `tmux` |
| `uv` and `uvx` | `uv` | `uv` | `uv` | `uv` |
| Yazi | `yazi` | `yazi` | `yazi` | `yazi` |
| `yq` (Mike Farah) | `yq` | `go-yq` | `go-yq` | `yq` |
| `zoxide` | `zoxide` | `zoxide` | `zoxide` | `zoxide` |
| Zsh | `zsh` | `zsh` | `zsh` | `zsh` |
| Zsh autosuggestions | `zsh-autosuggestions` | `zsh-autosuggestions` | `zsh-autosuggestions` | `zsh-autosuggestions` |
| Zsh syntax highlighting | `zsh-syntax-highlighting` | `zsh-syntax-highlighting` | `zsh-syntax-highlighting` | `zsh-syntax-highlighting` |
| Keychain CLI | macOS `security` | `libsecret` | `libsecret-tools` | `libsecret` |

## Configuration deployed

| Area | Destination or source | What dotfiles configures | Software source |
| --- | --- | --- | --- |
| Zsh environment | `~/.zshenv` | PATH, Neovim as editor, and local environment overrides | Package hook |
| Zsh login | `~/.zprofile` | Restores the managed PATH after macOS `path_helper` | Package hook |
| Interactive Zsh | `~/.zshrc` | History, completions, aliases, and `ports`, `rgs`, `rgf`, and Yazi's `y` helper. Loads fzf, zoxide, direnv, Starship, zsh-autosuggestions, and zsh-syntax-highlighting when present. | Package hook |
| Git | `~/.gitconfig`, `~/.config/git/` | Identity and optional 1Password SSH signing from `chezmoi init` answers, gh credential helpers, defaults, aliases, an opt-in per-repository pre-commit check, and a local include | Setup prerequisite |
| GitHub CLI | `~/.config/gh/config.yml` | HTTPS protocol and `gh co` for `gh pr checkout` | Package hook when available |
| Ghostty | `~/.config/ghostty/config.ghostty` | Mocha theme, JetBrains Mono Nerd Font, terminal layout, scrollback, shell integration, and clipboard shortcuts | Package hook when available |
| Starship | `~/.config/starship.toml` | Two-line prompt with Git status, language runtimes, command duration, and Mocha colors | Package hook when available |
| tmux | `~/.config/tmux/tmux.conf` | Mocha status bar and borders, mouse, scrollback, split and reload keys, and clipboard integration | Package hook |
| Yazi | `~/.config/yazi/` | Hidden files and sizes, Neovim text opener, Mocha theme, and the vendored full-border and Git status plugins | Package hook when available |
| Rex, Worktrunk | `~/.config/rex/`, `~/.config/worktrunk/config.toml` | Key bindings and project palette actions; worktree root from `chezmoi init` and ignored-file copy for new worktrees | Package hook (macOS Rex: vendor download) |
| macOS apps | VS Code, Ghostty extras, Mac Mouse Fix, Handy, Rex and AltTab preferences, macOS defaults | See [apps](docs/apps.md) | macOS Brewfile |
| 1Password SSH agent | `~/.config/1Password/ssh/agent.toml` | Key order from `chezmoi init`, only when answered | 1Password |
| Claude Code statusline | `~/.config/ccstatusline/settings.json` | Statusline layout | CLI tools script |
| Keychain helpers | `~/.local/bin/secret`, `~/.local/bin/secret-set` | Read and store items through the macOS Keychain or Linux Secret Service | Helpers deployed by chezmoi. On Linux, `secret-tool` uses an active Secret Service session. |
| Shared Mocha palette | `.chezmoidata/palette.json` | Colors for Ghostty, Starship, tmux, Yazi, and Zsh completion | Chezmoi template data |
| Pi instructions | `~/.pi/agent/` | Global and provider-specific guidance | [Pi profile](docs/configuration.md#pi-profile) |

Machine-local overrides and drop-ins live in `~/.config/zsh/{env.d,conf.d}/`,
`~/.zshenv.local`, `~/.zshrc.local`, and `~/.config/git/local.gitconfig`. GitHub CLI authentication is stored in
`~/.config/gh/hosts.yml`. See the [configuration guide](docs/configuration.md).

See the [docs map](docs/README.md) and [source verification](docs/verification.md).

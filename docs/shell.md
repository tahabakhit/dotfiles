# Shell

## What's managed

| Source | Target | Role |
| --- | --- | --- |
| `dot_zshenv` | `~/.zshenv` | PATH, editor defaults, and optional local environment |
| `dot_zprofile` | `~/.zprofile` | Restores the PATH order from `~/.zshenv` and keeps entries added by macOS `path_helper` |
| `dot_zshrc.tmpl` | `~/.zshrc` | History, completions, optional integrations, aliases and local overrides |
| `dot_local/bin/executable_secret`, `executable_secret-set` | `~/.local/bin/secret`, `~/.local/bin/secret-set` | Read and store items in the OS keychain |

Package-owned Zsh plugins load when found. Starship supplies the prompt,
zoxide adds `z`, fzf adds fuzzy history and completion, and direnv loads
environments you approve. The `y` helper changes the shell directory on a
successful Yazi exit using Yazi's cwd file. `ports` lists listening TCP
ports, and `rgs` and `rgf` search contents and file names. Worktrunk's shell
integration lets `wt switch` change directory, Bun's completions load when
Bun is installed, and on macOS an SSH session unlocks the login keychain
once, because macOS cannot show the unlock dialog over SSH.

### Keychain secrets

`secret NAME` reads an item. `secret-set NAME` stores it. Both accept ASCII
letters, digits and underscores. The service name is lowercased and underscores
become dashes. The account is the current user.

| Platform | Backend | Input for `secret-set` |
| --- | --- | --- |
| macOS | Keychain via `security` | Prompts twice |
| Linux | Secret Service via `secret-tool` | Terminal prompt or stdin |

Linux needs an active Secret Service session with an unlocked collection.
Export machine-specific variables in `~/.zshenv.local` or `~/.zshrc.local`
as appropriate. Other repositories and tools can add their own files to
`~/.config/zsh/env.d/` (every Zsh) or `~/.config/zsh/conf.d/` (interactive);
they are sourced in name order before the matching local file. See
[local overrides](configuration.md#machine-local-files-and-drop-ins).

## Changing it

Edit the source and preview with `chezmoi diff`. Open a new shell after
applying. Run Bash scripts using their shebang or with Bash explicitly.

## Verify

`sh tests/verify.sh` runs isolated Zsh startup, keychain helper mocks, and
completion and fzf widget tests.

## Rollback

Restore the earlier source and preview the affected targets. Login shell
selection and keychain items are managed through the operating system.

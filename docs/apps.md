# Apps

## What's managed

| Source | Target | Platforms |
| --- | --- | --- |
| `dot_config/yazi/` | `~/.config/yazi/` | All |
| `dot_config/rex/{init,projects}.lua` | `~/.config/rex/` | All |
| `dot_config/worktrunk/config.toml.tmpl` | `~/.config/worktrunk/config.toml` | All |
| `dot_config/ccstatusline/private_settings.json` | `~/.config/ccstatusline/settings.json` | All |
| `dot_config/private_moshi/config.toml` | `~/.config/moshi/config.toml` | All |
| `dot_config/private_1Password/private_ssh/private_agent.toml.tmpl` | `~/.config/1Password/ssh/agent.toml` | All, only with an `opSshAgentKeys` answer |
| `Library/private_Application Support/private_Code/User/{settings,keybindings}.json` | VS Code user settings and keybindings | macOS |
| `Library/private_Application Support/com.mitchellh.ghostty/config.ghostty` | macOS-only Ghostty settings, loaded after the shared config | macOS |
| `Library/.../com.nuebling.mac-mouse-fix/create_config.plist`, `.../com.pais.handy/create_settings_store.json` | Mac Mouse Fix and Handy | macOS |
| `macos/prefs/<domain>.plist` | Rex and AltTab preferences, written key by key | macOS |
| `dot_local/bin/executable_{ghostty,jb-ghostty,jb-ghostty-claude}` | Ghostty launchers (new window, from an IDE, with Claude Code) | macOS |

**Yazi** shows hidden files and sizes, opens text files in Neovim, draws rounded
full borders, and shows a Git status column. Its keymap keeps upstream
defaults and the theme comes from the shared palette. The two plugins are
vendored, unmodified official plugins with their MIT licences.
[`plugins/PROVENANCE.md`](../dot_config/yazi/plugins/PROVENANCE.md) records the
upstream revision and the update procedure. Chezmoi is their only writer: do
not run `ya pkg` over them.

**Rex** binds new tab, tab switching and reload keys, and adds one palette
action per project from the machine-local `~/.config/rex/projects.tsv`.

**Worktrunk** puts worktrees under the `worktreeRoot` answer and copies the
main checkout's ignored files into each new worktree before anything starts
in it.

**VS Code** settings cover appearance, editor, files, terminal, Git and
GitHub, and Python, Go, Markdown, YAML and TOML formatting. Telemetry and
built-in AI features are off. Settings Sync stays off; chezmoi is the source.

**Mac Mouse Fix and Handy** use `create_` sources: chezmoi writes them only
when the app has no config yet, and the app owns them afterwards. Licences,
devices and API keys are not stored.

**App preferences** in `macos/prefs/` are curated keys, not whole domains:
the script writes each key with `defaults write`, leaving window frames,
licences and update state alone. To refresh, export the domain and delete
window, licence and update keys before committing.

## Changing it

Edit the desired setting in the source and preview the named target. Scripts
rerun when their content or the files they read change.

## Verify

Run `sh tests/verify.sh` for source rendering, or `chezmoi verify -- <target>`
after an approved apply.

## Rollback

Restore the earlier settings in the source and preview the named targets.
Preferences already written with `defaults write` stay until changed again.

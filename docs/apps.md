# Apps

## What's managed

| Source | Target |
| --- | --- |
| `dot_config/yazi/yazi.toml` | `~/.config/yazi/yazi.toml` |
| `dot_config/yazi/theme.toml.tmpl` | `~/.config/yazi/theme.toml` |
| `dot_config/yazi/keymap.toml` | `~/.config/yazi/keymap.toml` |
| `dot_config/yazi/init.lua` | `~/.config/yazi/init.lua` |
| `dot_config/yazi/plugins/{full-border,git}.yazi/` | `~/.config/yazi/plugins/` |

Yazi shows hidden files and sizes, opens text files in Neovim, draws rounded
full borders, and shows a Git status column. Its keymap keeps upstream
defaults. The theme comes from the shared palette.

The two plugins are vendored, unmodified official plugins with their MIT
licences. [`plugins/PROVENANCE.md`](../dot_config/yazi/plugins/PROVENANCE.md)
records the upstream revision and the update procedure. Chezmoi is their only
writer: do not run `ya pkg` over them.

## Changing it

Edit the desired setting in the source and preview the named target.

## Verify

Run `sh tests/verify.sh` for source rendering, or `chezmoi verify -- ~/.config/yazi`
after an approved apply.

## Rollback

Restore the earlier settings in the source and preview the named targets.

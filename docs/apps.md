# Apps

## What's managed

| Source | Target |
| --- | --- |
| `dot_config/yazi/yazi.toml.tmpl` | `~/.config/yazi/yazi.toml` |
| `dot_config/yazi/theme.toml.tmpl` | `~/.config/yazi/theme.toml` |

Yazi shows hidden files and sizes, and opens text files in Neovim. Its
keymap uses upstream defaults. The theme comes from the shared palette.

## Changing it

Edit the desired setting in the source and preview the named target. Plugin
installation is local to Yazi. On a machine already using the Git status
plugin, keep its local Yazi initialization and set the following in the
local chezmoi configuration. The setting adds the Git fetchers for files
and directories.

```toml
[data]
yaziGitStatus = true
```

## Verify

Run `sh tests/verify.sh` for source rendering, or
`chezmoi verify -- ~/.config/yazi/yazi.toml ~/.config/yazi/theme.toml` after
an approved apply.

## Rollback

Restore the earlier settings in the source and preview the named targets.

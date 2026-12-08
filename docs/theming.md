# Theming

## What's managed

The Mocha palette in `.chezmoidata/palette.json` supplies colors to the
Ghostty, Starship, tmux and Yazi templates and to Zsh completion.

| Source | Target |
| --- | --- |
| `dot_config/ghostty/private_config.ghostty.tmpl` | `~/.config/ghostty/config.ghostty` |
| `dot_config/starship.toml.tmpl` | `~/.config/starship.toml` |
| `dot_config/tmux/tmux.conf.tmpl` | `~/.config/tmux/tmux.conf` |
| `dot_config/yazi/theme.toml.tmpl` | `~/.config/yazi/theme.toml` |
| `dot_zshrc.tmpl` | `~/.zshrc` |

Chezmoi writes the Ghostty config with mode 0600.

## Changing it

Edit the palette for shared colors. Review each affected render. Reload
Ghostty or restart Yazi after applying its config. Start a new Zsh for the
prompt and completion changes, and reload tmux with its native
`source-file` command when desired.

## Verify

Run `sh tests/verify.sh`. The theming suite checks the shared palette and
a color change across consumers in isolated renders.

## Rollback

Revert the palette or template edit, preview the affected paths and reload
the applications after applying the approved files.

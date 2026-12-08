# Install shared skills

The [public Skills repository](https://github.com/tahabakhit/skills) owns
the workstation skills. Chezmoi renders shared instructions but does not
install skills.

## Install on a workstation

```sh
npx skills add tahabakhit/skills -g -a pi --skill '*'
```

Choose the default symlink mode. The CLI installs one copy under
`~/.agents/skills/`. `rex skill setup` still owns `rex`.

On an existing workstation, preview the reviewed dotfiles revision first.
Confirm it no longer manages `~/.agents/skills/`, then archive the old
copies and their matching client links outside client discovery paths before
installing. Keep unrelated user and vendor skills. Use `npx skills ls -g`
and a fresh client session to check the result.

## Edit a skill

Use an independent checkout of the [Skills repository](https://github.com/tahabakhit/skills).
Edit that checkout, not the installed copy. The public catalog does not
contain private lab skills.

# Setup

## Set up a new computer

1. Install Git and chezmoi. Set up the native package manager before applying
   any configuration.
2. Clone the source and select it in the local chezmoi configuration.

   ```sh
   mkdir -p "$HOME/.local/share"
   git clone https://github.com/tahabakhit/dotfiles.git "$HOME/.local/share/dotfiles"
   chezmoi init --source "$HOME/.local/share/dotfiles"
   ```

   `chezmoi init` asks the [machine questions](configuration.md#machine-answers)
   (Git identity, optional 1Password signing key, extra GitHub hosts) and
   writes the answers and `sourceDir` to the local chezmoi configuration. For
   signing, install and sign in to the 1Password CLI first. Run
   `chezmoi source-path` and confirm it points to the clone's root before
   using plain chezmoi commands.

   Cloning over HTTPS does not require a GitHub account. Before applying
   `~/.gitconfig`, move other Git settings you want to keep into the
   [local Git include](configuration.md#machine-local-files-and-drop-ins).
3. Preview the files and the default [OS package hook](software.md#install-the-tools).
   Check the [first-apply migration steps](#preserve-existing-configuration)
   if you already have configuration at any of the managed paths.

   ```sh
   chezmoi diff
   chezmoi apply --less-interactive
   ```

   Chezmoi asks before changing pre-existing targets. Choose `skip` to
   preserve a target or `quit` to stop. Confirm directory mode changes and
   replacements individually after checking the preview.
   If enabled, the OS package hook runs before deploying configuration and
   can ask for confirmation or elevated privileges. A full apply can also
   install [Pi Terminal UI](../agents/docs/how-to/pi-profiles.md#install-the-packages)
   when Pi is initialized.
   Launch Zsh to try it. If desired, change the account login shell using the
   OS account tools. The [machine-local files](configuration.md#machine-local-files-and-drop-ins)
   section covers signing, credential helpers and shell overrides.

For a file-only apply, add `--exclude=scripts` to both commands. To keep
both install hooks disabled on future applies, set `softwareSetup = false`
and `piTerminalUI = false` under `[data]` in `chezmoi edit-config`.

## Preserve existing configuration

Chezmoi records its conflict baseline when it writes a target. Before first
adoption, a plain apply can replace existing files and directories. Review
the diff and keep a private copy of any local configuration you plan to
replace before running apply.

- Move existing Git settings you want to keep into
  `~/.config/git/local.gitconfig`. Review includes and signing or credential
  settings before adopting the supplied `~/.gitconfig`.
- Inspect existing Pi instructions under `~/.pi/agent/` that the preview would replace.
- Keep local variants of other files in the documented
  [machine-local overrides](configuration.md#machine-local-files-and-drop-ins) where available.

For an unattended apply after preview, use `--less-interactive` with
`--error-on-conflict`. Chezmoi stops at pre-existing targets that differ,
including directories with different permissions. Chezmoi may have applied
earlier targets and run the package hook by then.

## Pi instructions

Dotfiles renders Pi's global instructions on every machine from its own
checkout, whether or not Pi is installed yet. Edit `agents/shared/instructions.md` to change the working
conventions.

```sh
chezmoi diff -- ~/.pi/agent/AGENTS.md
chezmoi apply --less-interactive -- ~/.pi/agent/AGENTS.md
```

Start a fresh agent session after applying updated instructions.
Dotfiles does not install or remove skills. See the
[skills guide](../agents/docs/how-to/skills.md) for separate installation.

## Cut over an existing host

1. Record the current source with `chezmoi source-path`. Keep that checkout.
   Use a separate, clean Dotfiles deploy clone at `~/.local/share/dotfiles`.
   If the existing clone comes from the original private history, keep it
   private and use a fresh clone in a separate directory. Do not fetch the
   public history into it. Set `revision` to the full reviewed Dotfiles commit.

   ```sh
   deploy="$HOME/.local/share/dotfiles"
   # Use a new path (for example, dotfiles-public) if this holds the old history.
   test -e "$deploy" ||
       git clone --no-checkout https://github.com/tahabakhit/dotfiles.git "$deploy"
   ```

   For a new clone, check out the reviewed commit to populate the tree. For
   an existing clone, first require empty `git status --porcelain`. Record
   its current commit for rollback.

   ```sh
   git -C "$deploy" fetch origin
   git -C "$deploy" switch --detach "$revision"
   git -C "$deploy" rev-parse HEAD
   ```

2. Use the same umask for preview, apply, and verify. Select the standalone
   source with `--source "$deploy"` for the first preview. Review the file
   and package previews separately.

   ```sh
   umask 022
   chezmoi --source "$deploy" status --exclude=scripts
   chezmoi --source "$deploy" diff --exclude=scripts
   chezmoi --source "$deploy" diff --include=scripts
   ```

   The first status column compares the destination against the last recorded
   write. Review local edits and move retained settings into the
   [machine-local overrides](configuration.md#machine-local-files-and-drop-ins).

   Record existing Pi package sources with `pi list`. Save the three provider
   symlinks with the affected targets and keep their original checkout.
   An initialized Pi should show only a source path change in these links.
   Use [Pi's package switch](../agents/docs/how-to/pi-profiles.md#move-off-an-older-installation)
   to migrate package registrations separately. Do not register the old and
   new copy of an extension at the same time.
3. Before applying, pause other chezmoi writes. Save the active TOML and
   persistent state file in a private directory. Record the approved target
   list. Save each existing target with its modes and symlinks, and record
   absent targets separately. For a directory mode change, save its metadata
   without copying unrelated files under it. Keep this snapshot outside Git.
4. With approval, set the top-level `sourceDir` in the active TOML to the
   absolute deploy checkout path. Put it before any TOML table. Confirm
   `chezmoi source-path` points to the Dotfiles clone root. Repeat the preview
   from the new default source. Apply only the reviewed paths. Use the same
   `--exclude=scripts --recursive=false` flags
   for the final path-specific preview, apply, and verify. Start with
   `--less-interactive --error-on-conflict` on the apply. If a reviewed
   replacement stops on a conflict, recheck its snapshot and preview before
   explicitly confirming that target. Review and run the
   [package hook](software.md#preview-and-rerun) separately.
5. Check ordinary `chezmoi diff`, then run `chezmoi verify` and open fresh
   client sessions. Run the [source gate](verification.md) and the affected
   application checks.

   Check that Pi's provider links resolve into the stable clone and that
   `pi list` shows no stale registrations from a retired checkout. This source
   change does not replace native client settings, system-managed Claude policy,
   or launchd jobs. If a job still uses an old checkout path, retain that
   checkout until its separate migration and recovery check succeed.

Restore the saved TOML to undo a source switch before any apply. To roll
back a partial apply, also restore the recorded paths and their metadata,
remove only files the apply created at previously absent paths, and
restore the saved persistent state while chezmoi is idle. Restore the
previous deploy commit if it changed. Recheck `chezmoi source-path` and
compare status with the saved pre-cutover status. The file snapshot does not
undo a package transaction.
Roll back Pi's package registrations separately if you switched them.

## Update and verify

In the stable deploy checkout, fetch and select the next reviewed revision
as in [Cut over an existing host](#cut-over-an-existing-host). A full apply
also runs enabled, pending hooks. Use `--exclude=scripts` for file-only
maintenance. Use
`chezmoi verify --exclude=scripts -- <target>` after an apply. The
[source gate](verification.md) works without touching the destination.

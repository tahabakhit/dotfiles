# Agent rules for pc-cachyos

This host area is the working directory for fixing this workstation. Read `README.md` first.

- Before changing the system, say what you will change and how to undo it. Prefer read-only checks first
  (`systemctl status`, `journalctl`, `pacman -Qi`, `ls`).
- Anything that needs root, installs or removes packages, or edits files under `/etc` or `/usr`: show the exact commands and let the owner run them (`! <command>` in the session) unless they said to run them.
- A fix to a file chezmoi manages belongs in [Dotfiles](../../../AGENTS.md).
- For host fixes, record the symptom, cause, commands, checks, and rollback.
  Do not rewrite historical records.
- Never record secrets, tokens, passwords or full personal paths from other people. Check with `gitleaks` before committing.
- Commit only when asked.

# dotfiles

This repository owns portable home configuration, the Pi profile, and workstation runbooks.

- Use native chezmoi. The package hook reads `packages/` and invokes the
  native package manager. Keep account changes and service activation outside
  chezmoi. Edit shared instructions in `agents/shared/instructions.md`.
  Manage skills separately using the [skills guide](agents/docs/how-to/skills.md).
- Keep machine IDs, credentials, caches and generated state out of Git.
  Preserve local overrides. Source changes do not authorize live changes or
  deletions. Use a native preview before an approved apply. Review scripts
  when the apply includes package installation.
- Read the owning [topic doc](docs/README.md) before changing an area. Update
  current docs with their source, target and verification changes.
- Run `sh tests/verify.sh` and `gitleaks git --staged` before committing.
  Submit verified changes through this repository's PR workflow.

See [contributing](docs/contributing.md) and [verification](docs/verification.md).

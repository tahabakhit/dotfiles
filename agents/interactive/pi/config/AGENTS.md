# Pi profile

- Keep personal instructions in `profile/`. Extension code, tests, and publishing are managed outside this repository.
- Pi's native commands own package registrations and settings. Do not add an extension copy here or edit a live profile as part of a source change.
- Test profile changes with `sh tests/verify.sh` from the Dotfiles root. Use an isolated Pi profile for runtime checks.

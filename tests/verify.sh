#!/bin/sh
# Source-only gate. Suites use disposable homes.
set -eu
repo=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
cd "$repo"
for tool in chezmoi zsh bash git jq; do
    command -v "$tool" > /dev/null 2>&1 || {
        printf 'Missing prerequisite: %s\n' "$tool" >&2
        exit 1
    }
done

for suite in tests/configuration-targets.sh tests/software-packages.sh tests/shell-startup.sh tests/shell-tooling.sh \
    tests/pi-terminal-ui.sh tests/shell-helpers.sh tests/theming.sh; do
    sh "$suite"
done

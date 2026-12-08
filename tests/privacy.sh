#!/bin/sh
# Exercise the real hook and CI scanner in a disposable Git repo.
set -eu
repo=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT HUP INT TERM
export HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/config" GIT_CONFIG_NOSYSTEM=1
mkdir "$HOME" "$XDG_CONFIG_HOME" "$tmp/repo"
cd "$tmp/repo"
git init -q -b main
git config user.name Fixture
git config user.email fixture@example.org
cp "$repo/.gitleaks.toml" .
printf '%s\n' 'Public configuration example' > README.md
git add .
git commit -qm baseline

blocked() {
    if "$@" >"$tmp/scan" 2>&1; then
        printf '%s\n' 'Expected privacy check to block synthetic finding.' >&2
        exit 1
    else
        code=$?
        if [ "$code" -ne 1 ]; then
            printf 'Unexpected scan exit: %s\n' "$code" >&2
            exit 1
        fi
    fi
}

mkdir hooks
cp "$repo/.githooks/pre-commit" hooks/
git config core.hooksPath hooks
sh "$repo/scripts/check-privacy.sh"
printf '%s\n' 'More portable defaults' >> README.md
git add README.md
git commit -qm 'Clean fixture passes hook'
base=$(git rev-parse HEAD)
for rule in tailnet private-endpoint internal-repository default-secret personal-path; do
    # Assemble examples at runtime so the tracked fixture contains no findings.
    case "$rule" in
        tailnet) value=$(printf '%s.%s' 'fixture.example' 'ts.net') ;;
        private-endpoint) value=$(printf '%s.%s' '192' '168.71.55') ;;
        internal-repository) value=$(printf '%s/%s' 'https://github.com/tahabakhit' 'dari') ;;
        personal-path) value=$(printf '/%s/%s' 'Users' 'fixture-owner') ;;
        default-secret) value=$(printf '%s%s%s' 'ghp_' 'Ab3DeFgHiJkLmNoPqR' 's7UvWxYz8Aa0BbCcDd') ;;
    esac
    printf '%s\n' "$value" > fixture.txt
    git add fixture.txt
    blocked hooks/pre-commit
    grep -Fq "leaks found:" "$tmp/scan"
    if grep -Fq "$value" "$tmp/scan"; then
        printf '%s\n' 'Synthetic finding was not redacted.' >&2
        exit 1
    fi
done
# Git itself refuses the commit with the enabled hook.
blocked git commit -qm blocked
test "$(git rev-parse HEAD)" = "$base"

# Simulate a contributor bypassing their hook, then removing the leak.
git switch -qc feature
git -c core.hooksPath=/dev/null commit -qm 'Introduce fixture'
git rm -q fixture.txt
git commit -qm 'Remove fixture'
printf '{"before":"%s"}\n' "$base" > "$tmp/event.json"
blocked sh "$repo/scripts/check-privacy.sh" push "$tmp/event.json"
grep -Fq "leaks found:" "$tmp/scan"

# The PR checkout is a merge commit, not necessarily the contributor's HEAD.
git switch -q main
printf '%s\n' 'Unrelated default branch change' >> README.md
git add README.md
git commit -qm 'Advance base'
pr_base=$(git rev-parse HEAD)
git merge --no-ff -qm 'Synthetic PR merge' feature
printf '{"pull_request":{"base":{"sha":"%s"}}}\n' "$pr_base" > "$tmp/event.json"
blocked sh "$repo/scripts/check-privacy.sh" pull_request "$tmp/event.json"
grep -Fq "leaks found:" "$tmp/scan"

# New branches exclude commits already in the existing default branch.
git update-ref refs/remotes/origin/main HEAD
printf '%s\n' '{"before":"0000000000000000000000000000000000000000","ref":"refs/heads/candidate","repository":{"default_branch":"main"}}' > "$tmp/event.json"
sh "$repo/scripts/check-privacy.sh" push "$tmp/event.json"

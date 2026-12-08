#!/bin/sh
# Scan the committed tree and the commits introduced by a GitHub event.
set -eu
cd "$(git rev-parse --show-toplevel)"
event=${1:-manual}
payload=${2:-}
tip=$(git rev-parse HEAD)
base=
case "$event" in
    pull_request)
        # GitHub checks out the PR merge commit: inspect its commits and tree.
        base=$(jq -er '.pull_request.base.sha' "$payload")
        ;;
    push)
        base=$(jq -er '.before' "$payload")
        if [ "$base" = 0000000000000000000000000000000000000000 ]; then
            # A new branch has no previous tip. Exclude the existing default
            # branch only when pushing another branch, not on the initial push.
            default=$(jq -er '.repository.default_branch' "$payload")
            ref=$(jq -er '.ref' "$payload")
            base=
            if [ "$ref" != "refs/heads/$default" ]; then
                base=$(git rev-parse --verify --quiet "refs/remotes/origin/$default^{commit}" || :)
            fi
        fi
        ;;
    manual|workflow_dispatch) ;;
    *) printf 'Unsupported privacy scan event: %s\n' "$event" >&2; exit 2 ;;
esac

# If a prior push tip vanished (e.g. after a force push), scan all of HEAD.
# Never fall back to a shallow or partial history check.
test "$(git rev-parse --is-shallow-repository)" = false || {
    printf '%s\n' 'Privacy checks need a full clone.' >&2
    exit 2
}
range=$tip
if [ -n "$base" ] && git cat-file -e "$base^{commit}" 2>/dev/null; then
    range=$base..$tip
fi

policy=$PWD/.gitleaks.toml
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT HUP INT TERM
mkdir "$tmp/tree"
git archive -o "$tmp/snapshot.tar" "$tip"
tar -xf "$tmp/snapshot.tar" -C "$tmp/tree"
gitleaks dir --config "$policy" --redact=100 --no-banner "$tmp/tree"
gitleaks git --config "$policy" --redact=100 --no-banner --log-opts="--diff-merges=first-parent $range" .

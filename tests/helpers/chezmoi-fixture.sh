# shellcheck shell=sh disable=SC2154 # $repo is set by the sourcing suite.
# Shared chezmoi fixture for shell suites with a disposable destination.
#
#   repo=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
#   . "$repo/tests/helpers/chezmoi-fixture.sh"
#   fixture_init
#   data='{"chezmoi":{"os":"linux","arch":"amd64"}}'
#   cm managed
#
# fixture_init creates $tmp (removed on exit) with a home, XDG directories and a
# snapshot of the reviewed source: no Git metadata, live configuration or notes/.
# Its argument becomes the fixture's chezmoi.toml (printf %b escapes allowed).

fixture_init() {
    tmp=$(mktemp -d)
    trap 'rm -rf -- "$tmp"' EXIT HUP INT TERM
    fixture_source="$tmp/isolated source"
    for dir in home 'isolated source' working-tree config cache data state runtime tmp; do
        mkdir -p "$tmp/$dir"
    done
    cp -R "$repo"/.chezmoiignore "$repo"/.chezmoidata "$repo"/.chezmoitemplates \
        "$repo"/agents "$repo"/packages "$repo"/macos "$repo"/scripts "$repo"/systems \
        "$repo"/Library "$repo"/dot_* "$repo"/private_dot_* "$fixture_source/"
    printf '%b\n' "${1-}" > "$tmp/chezmoi.toml"
}

# Run chezmoi with $data as override data and $fixture_home as the destination
# (default $tmp/home).
cm() {
    (
        home=${fixture_home:-$tmp/home}
        source_dir=$fixture_source
        cd "$source_dir" && env -i PATH="${fixture_path:-$PATH}" HOME="$home" \
            XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" \
            XDG_DATA_HOME="$tmp/data" XDG_STATE_HOME="$tmp/state" \
            XDG_RUNTIME_DIR="$tmp/runtime" TMPDIR="$tmp/tmp" \
            chezmoi --source "$source_dir" --working-tree "$tmp/working-tree" \
            --destination "$home" --cache "$tmp/cache/chezmoi" \
            --config "$tmp/chezmoi.toml" --persistent-state "$tmp/state/chezmoi.boltdb" \
            --refresh-externals=never --override-data "${data:?set data before cm}" "$@"
    )
}

# Point the fixture's .zshrc at $tmp/packages instead of host plugin directories
# and drop inherited optional completion paths, so host packages never make a
# shell test pass. Core Zsh autoload directories stay.
fixture_zsh_packages() {
    mkdir -p "$tmp/packages/usr/share/zsh/site-functions"
    printf '#compdef fixture-tool\n_fixture_tool() { :; }\n' \
        > "$tmp/packages/usr/share/zsh/site-functions/_fixture_tool"
    {
        # These expressions are expanded by the fixture Zsh, not this shell.
        # shellcheck disable=SC2016
        printf '%s\n' 'fpath=(${fpath:#*/site-functions})' 'fpath=(${fpath:#*/zsh-completions})' \
            'fpath=(${fpath:#*/vendor-functions})' 'fpath=(${fpath:#*/vendor-completions})'
        sed -e "s|/opt/homebrew/opt/fzf|$tmp/packages/opt/homebrew/opt/fzf|g" \
            -e "s|/opt/homebrew/share|$tmp/packages/opt/homebrew/share|g" \
            -e "s|/usr/local/share|$tmp/packages/usr/local/share|g" \
            -e "s|/usr/share|$tmp/packages/usr/share|g" \
            "$repo/dot_zshrc.tmpl"
    } > "$fixture_source/dot_zshrc.tmpl"
}

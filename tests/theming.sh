#!/bin/sh
# Render only: isolated chezmoi state and Zsh home, no apply or app reloads.
set -eu
# Keep fixture completion paths private even under a group-writable CI umask.
# Repro/regression: (umask 0002; sh tests/theming.sh). Keep real compaudit enabled.
umask 0077
repo=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
zsh_bin=$(command -v zsh)
# shellcheck source=helpers/chezmoi-fixture.sh
. "$repo/tests/helpers/chezmoi-fixture.sh"
fixture_init
mkdir -p "$tmp/bin"
fixture_zsh_packages
# Model Ubuntu's inherited vendor paths and insecure immediate parent without
# changing host permissions. Real compaudit must reject these if filtering regresses.
mkdir -p "$tmp/host-zsh/vendor-functions" "$tmp/host-zsh/vendor-completions"
chmod 0770 "$tmp/host-zsh" "$tmp/host-zsh/vendor-functions" "$tmp/host-zsh/vendor-completions"
fail() {
    printf 'FAIL: %s\n' "$*" >&2
    exit 1
}
expect_line() { grep -Fqx -- "$2" "$1" || fail "$1: missing $2"; }
render_set() {
    mkdir -p "$tmp/$1"
    cm cat "$tmp/home/.config/ghostty/config.ghostty" > "$tmp/$1/ghostty"
    cm cat "$tmp/home/.zshrc" > "$tmp/$1/zsh"
    cm cat "$tmp/home/.config/starship.toml" > "$tmp/$1/starship"
}
check_zsh() {
    "$zsh_bin" -f -n "$tmp/$1/zsh"
    # Source only the rendered fixture, not live user configuration.
    # shellcheck disable=SC2016
    env -i HOME="$tmp/home" ZDOTDIR="$tmp/home" XDG_CONFIG_HOME="$tmp/config" \
        XDG_DATA_HOME="$tmp/data" XDG_CACHE_HOME="$tmp/cache" XDG_STATE_HOME="$tmp/state" \
        XDG_RUNTIME_DIR="$tmp/runtime" TMPDIR="$tmp/tmp" \
        PATH="$tmp/bin" TERM=xterm TEST_CONFIG="$tmp/$1/zsh" EXPECT_BLUE="$2" EXPECT_OVERLAY="$3" \
        TEST_COMPLETION_DIR="$tmp/packages/usr/share/zsh/site-functions" TEST_HOST_ZSH="$tmp/host-zsh" \
        "$zsh_bin" -d -f -i -c '
            fpath=("$TEST_HOST_ZSH/vendor-functions" "$TEST_HOST_ZSH/vendor-completions" $fpath)
            source "$TEST_CONFIG"
            for directory in $fpath; do
                [[ $directory != */vendor-functions && $directory != */vendor-completions ]] || exit 1
                [[ $directory != */site-functions && $directory != */zsh-completions ]] ||
                    [[ $directory == "$TEST_COMPLETION_DIR" ]] || exit 1
            done
            if [[ $fpath[(Ie)$TEST_COMPLETION_DIR] -eq 0 || ${_comps[fixture-tool]} != _fixture_tool ]]; then
                print -u2 "Completion fixture registration failed; auditing search paths"
                autoload -Uz compaudit
                compaudit
                exit 1
            fi
            zstyle -a ":completion:*" list-colors colors || exit 1
            [[ ${colors[*]} == "di=38;2;$((16#${EXPECT_BLUE[1,2]}));$((16#${EXPECT_BLUE[3,4]}));$((16#${EXPECT_BLUE[5,6]}))" ]] || exit 1
            [[ $ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE == "fg=$EXPECT_OVERLAY" ]] || exit 1
        '
}

jq -e '.palette as $p |
    ($p.name | test("^[a-z][a-z0-9_]*$")) and
    ($p.colors | length == 26) and
    (all($p.colors[]; test("^#[0-9a-f]{6}$"))) and
    ($p.ansi | length == 16) and
    (all($p.ansi[]; $p.colors[.] != null))' "$repo/.chezmoidata/palette.json" > /dev/null

# Check resolved data, not just the source JSON.
data='{"chezmoi":{"os":"linux","hostname":"test-palette","osRelease":{"id":"cachyos"}}}'
cm data --format=json | jq '.palette' > "$tmp/palette.json"
render_set default
text=$(jq -r '.colors.text' "$tmp/palette.json")
base=$(jq -r '.colors.base' "$tmp/palette.json")
blue=$(jq -r '.colors.blue' "$tmp/palette.json")
expect_line "$tmp/default/ghostty" "foreground = $text"
expect_line "$tmp/default/ghostty" "background = $base"
name=$(jq -r '.name' "$tmp/palette.json")
expect_line "$tmp/default/starship" "palette = '$name'"
expect_line "$tmp/default/starship" "[palettes.$name]"
jq -r '.colors | to_entries[] | "\(.key) = '\''\(.value)'\''"' "$tmp/palette.json" |
    while IFS= read -r line; do expect_line "$tmp/default/starship" "$line"; done
jq -r '. as $p | .ansi | to_entries[] | "\(.key) \($p.colors[.value])"' "$tmp/palette.json" |
    while read -r index color; do
        expect_line "$tmp/default/ghostty" "palette = $index=$color"
    done
overlay=$(jq -r '.colors.overlay1' "$tmp/palette.json")
check_zsh default "${blue#\#}" "$overlay"

# Palette edits reach all consumers, ANSI aliases and suggestion styling.
data='{"chezmoi":{"os":"linux","hostname":"test-palette","osRelease":{"id":"cachyos"}},"palette":{"colors":{"blue":"#123456","overlay1":"#abcdef"}}}'
render_set changed
expect_line "$tmp/changed/ghostty" 'palette = 4=#123456'
expect_line "$tmp/changed/ghostty" 'palette = 12=#123456'
expect_line "$tmp/changed/starship" "blue = '#123456'"
check_zsh changed 123456 '#abcdef'
for app in ghostty zsh starship; do
    if cmp -s "$tmp/default/$app" "$tmp/changed/$app"; then fail "$app ignores palette change"; fi
done

if command -v starship > /dev/null 2>&1; then
    mkdir -p "$tmp/cache"
    for variant in default changed; do
        env -i PATH="$PATH" HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/config" \
            XDG_DATA_HOME="$tmp/data" XDG_CACHE_HOME="$tmp/cache" \
            XDG_STATE_HOME="$tmp/state" XDG_RUNTIME_DIR="$tmp/runtime" TMPDIR="$tmp/tmp" \
            STARSHIP_CONFIG="$tmp/$variant/starship" \
            starship print-config > "$tmp/$variant/parsed-starship" 2> "$tmp/$variant/starship-errors"
        if [ -s "$tmp/$variant/starship-errors" ]; then
            fail "Starship reported errors for $variant: $(cat "$tmp/$variant/starship-errors")"
        fi
    done
    expect_line "$tmp/changed/parsed-starship" 'blue = "#123456"'
    printf 'theming: installed Starship parsed default and changed palettes\n'
else
    printf 'theming: Starship parser check skipped (not installed)\n'
fi

# Linux and macOS render the same preferences. No hardcoded app hex colors.
data='{"chezmoi":{"os":"linux","hostname":"test-palette","osRelease":{"id":"arch"}}}'
render_set arch
for app in ghostty zsh starship; do cmp "$tmp/default/$app" "$tmp/arch/$app"; done
if grep -En '#[[:xdigit:]]{6}|hex:[[:xdigit:]]{6}' \
    "$repo/dot_config/ghostty/private_config.ghostty.tmpl" \
    "$repo/dot_zshrc.tmpl" \
    "$repo/dot_config/starship.toml.tmpl"; then
    fail 'app templates duplicate palette hex colors'
fi

data='{"chezmoi":{"os":"darwin","arch":"arm64"}}'
render_set macos
for app in ghostty zsh starship; do cmp "$tmp/default/$app" "$tmp/macos/$app"; done
printf 'theming checks: ok (shared palette across Linux and macOS)\n'

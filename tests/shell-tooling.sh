#!/bin/sh
# Inert package fixtures only; no live startup, downloads, apply or installers.
# shellcheck disable=SC2016
set -eu
# Keep fixture completion paths private even under a group-writable CI umask.
# Repro/regression: (umask 0002; sh tests/shell-tooling.sh). Keep real compaudit enabled.
umask 0077
repo=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
zsh_bin=$(command -v zsh)
bash_bin=$(command -v bash)
cm_bin=$(command -v chezmoi)
tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT HUP INT TERM
fail() {
    printf 'FAIL: %s\n' "$*" >&2
    exit 1
}
mkdir -p "$tmp/source/.chezmoidata" "$tmp/render-home" "$tmp/config" "$tmp/cache" "$tmp/data" "$tmp/state" "$tmp/runtime" "$tmp/tmp"
cp "$repo/.chezmoidata/palette.json" "$tmp/source/.chezmoidata/"
: > "$tmp/chezmoi.toml"
env -i PATH="$PATH" HOME="$tmp/render-home" XDG_CONFIG_HOME="$tmp/config" \
    XDG_CACHE_HOME="$tmp/cache" XDG_DATA_HOME="$tmp/data" XDG_STATE_HOME="$tmp/state" \
    XDG_RUNTIME_DIR="$tmp/runtime" TMPDIR="$tmp/tmp" \
    "$cm_bin" --source "$tmp/source" --working-tree "$tmp/source" \
    --destination "$tmp/render-home" --config "$tmp/chezmoi.toml" \
    --cache "$tmp/cache/chezmoi" --persistent-state "$tmp/state/chezmoi.boltdb" \
    --refresh-externals=never execute-template < "$repo/dot_zshrc.tmpl" > "$tmp/rendered"

cat > "$tmp/integration.zsh" << 'MOCK'
(( ! ${+FZF_ALT_C_COMMAND} )) || exit 31
(( $+functions[compdef] )) || exit 32
print -r -- fzf >> "$TEST_LOG"
fzf-history-widget() { :; }
fzf-file-widget() { :; }
fzf-cd-widget() { :; }
zle -N fzf-history-widget
zle -N fzf-file-widget
zle -N fzf-cd-widget
bindkey '^R' fzf-history-widget
bindkey '^T' fzf-file-widget
[[ ${FZF_ALT_C_COMMAND-unset} != '' ]] && bindkey '\ec' fzf-cd-widget
MOCK
cat > "$tmp/autosuggestions.zsh" << 'MOCK'
(( $+functions[compdef] )) || exit 33
[[ ${_comps[fixture-tool]} == _fixture_tool ]] || exit 34
[[ ${ZSH_AUTOSUGGEST_STRATEGY[*]} == history ]] || exit 35
[[ -n $ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE ]] || exit 36
print -r -- "autosuggestions:$MOCK_ORIGIN" >> "$TEST_LOG"
MOCK
cat > "$tmp/highlighting.zsh" << 'MOCK'
[[ ${ZSH_AUTOSUGGEST_STRATEGY[*]} == history ]] || exit 37
print -r -- "highlighting:$MOCK_ORIGIN" >> "$TEST_LOG"
# Wrap widget registration: any later integration changing widgets is a failure.
functions[zle]='print -r -- late-widget >> "$TEST_LOG"; builtin zle "$@"'
MOCK
cat > "$tmp/assert.zsh" << 'ASSERT'
source "$TEST_CONFIG"
for directory in $fpath; do
    [[ $directory != */vendor-functions && $directory != */vendor-completions ]] || exit 56
    [[ $directory != */site-functions && $directory != */zsh-completions ]] ||
        [[ $directory == "$TEST_PACKAGES"/* ]] || exit 56
done
# Executing Bash is supported; sourcing arbitrary Bash into Zsh is not tested.
for name in cd ls cat find grep; do
    (( ! $+aliases[$name] && ! $+galiases[$name] && ! $+saliases[$name] )) || exit 40
done
expected=$'bash:<arg with spaces>:<--test>'
[[ $(bash "$BASH_SCRIPT" 'arg with spaces' --test) == $expected ]] || exit 41
[[ $("$BASH_SCRIPT" 'arg with spaces' --test) == $expected ]] || exit 42
if [[ ! -o interactive ]]; then
    (( ! $+functions[compdef] )) || exit 43
    [[ -z ${ZSH_AUTOSUGGEST_STRATEGY-} && ! -d $XDG_STATE_HOME/zsh ]] || exit 44
    exit 0
fi
[[ -o INTERACTIVE_COMMENTS ]] || exit 45
(( $+functions[compdef] && ! $+functions[_dotfiles_source_plugin] )) || exit 46
zstyle -a ':completion:*' menu values
[[ ${values[*]} == select ]] || exit 47
zstyle -a ':completion:*' matcher-list values
[[ ${values[*]} == 'm:{a-zA-Z}={A-Za-z}' ]] || exit 48
[[ ${ZSH_AUTOSUGGEST_STRATEGY[*]} == history ]] || exit 49
if [[ $EXPECT_PACKAGES == yes ]]; then
    [[ ${_comps[fixture-tool]} == _fixture_tool ]] || exit 50
    [[ $fpath[(Ie)$COMPLETION_DIR] -gt 0 ]] || exit 51
fi
if [[ $EXPECT_FZF == yes ]]; then
    [[ -o zle && -t 0 && -t 1 ]] || exit 57
    [[ $(bindkey '^R') == *fzf-history-widget* ]] || exit 52
    [[ $(bindkey '^T') == *fzf-file-widget* ]] || exit 53
    [[ $(bindkey '\ec') == *fzf-cd-widget* ]] || exit 55
else
    (( ! $+widgets[fzf-history-widget] && ! $+widgets[fzf-file-widget] )) || exit 54
fi
ASSERT

# A real disposable PTY exercises production's ZLE/TTY guard, not a rewritten
# condition. Only fixture startup is sourced; host user startup stays disabled.
cat > "$tmp/pty.zsh" << 'PTY'
zmodload zsh/zpty || exit 60
child_command='trap '\''print -r -- "__TEST_EXIT__:$?"'\'' EXIT; source "$TEST_ASSERT"'
zpty fixture "${(q)TEST_ZSH_BIN} -d -f ${(q)TEST_MODE} ${(q)child_command}" || exit 61
zpty -r fixture output $'*__TEST_EXIT__:*\n' || { zpty -d fixture; exit 62; }
zpty -d fixture
[[ ${output//$'\r'/} == $'__TEST_EXIT__:0\n' ]] || { print -ru2 -- "$output"; exit 63; }
PTY

prepare() {
    base=$tmp/$1
    packages=$base/packages
    mkdir -p "$base/home" "$base/bin" "$base/state" "$packages"
    # Literal production roots are remapped only in a disposable rendered copy.
    # Remove inherited optional completions; retain core autoloads like compinit.
    {
        printf '%s\n' 'fpath=(${fpath:#*/site-functions})' 'fpath=(${fpath:#*/zsh-completions})' \
            'fpath=(${fpath:#*/vendor-functions})' 'fpath=(${fpath:#*/vendor-completions})'
        sed -e "s|/opt/homebrew/opt/fzf|$packages/opt/homebrew/opt/fzf|g" \
            -e "s|/opt/homebrew/share|$packages/opt/homebrew/share|g" \
            -e "s|/usr/local/share|$packages/usr/local/share|g" \
            -e "s|/usr/share|$packages/usr/share|g" \
            "$tmp/rendered"
    } > "$base/zshrc"
    ln -s "$bash_bin" "$base/bin/bash"
    printf '#!%s\nprintf '\''bash:<%%s>:<%%s>\\n'\'' "$1" "$2"\n' "$bash_bin" > "$base/bash script"
    chmod +x "$base/bash script"
    # Fail and log any attempted startup network, package discovery or install.
    for tool in curl wget git brew pacman dnf npm; do
        printf '#!/bin/sh\nprintf "forbidden:%%s\\n" "%s" >> "$TEST_LOG"\nexit 99\n' "$tool" > "$base/bin/$tool"
        chmod +x "$base/bin/$tool"
    done
    : > "$base/log"
}
plugin_pair() {
    root=$1 origin=$2
    for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
        mkdir -p "$root/$plugin"
        case $plugin in
        zsh-autosuggestions) fixture=$tmp/autosuggestions.zsh ;;
        *) fixture=$tmp/highlighting.zsh ;;
        esac
        {
            printf 'MOCK_ORIGIN=%s\n' "$origin"
            cat "$fixture"
        } > "$root/$plugin/$plugin.zsh"
    done
}
completion() {
    completion_dir=$1
    mkdir -p "$completion_dir"
    printf '#compdef fixture-tool\n_fixture_tool() { :; }\n' > "$completion_dir/_fixture_tool"
}
fzf_stub() {
    printf '#!/bin/sh\n[ "$*" = --zsh ] || exit 98\nprintf "fzf-command\\n" >> "$TEST_LOG"\n' > "$base/bin/fzf"
    case $1 in
    modern) printf 'exec /bin/cat "%s"\n' "$tmp/integration.zsh" >> "$base/bin/fzf" ;;
    failure) printf 'printf "unsupported version\\n" >&2\nexit 2\n' >> "$base/bin/fzf" ;;
    esac
    chmod +x "$base/bin/fzf"
}
run_case() {
    mode=$1 expected=$2 expect_packages=$3 expect_fzf=$4
    transport=${5:-pty}
    : > "$base/log"
    if [ "$mode" = -ic ] && [ "$transport" = pty ]; then
        set -- "$zsh_bin" -d -f "$tmp/pty.zsh"
    else
        set -- "$zsh_bin" -d -f "$mode" 'source "$TEST_ASSERT"'
    fi
    env -i HOME="$base/home" ZDOTDIR="$base/home" PATH="$base/bin" TERM=xterm \
        XDG_CONFIG_HOME="$base/config" XDG_CACHE_HOME="$base/cache" \
        XDG_DATA_HOME="$base/data" XDG_STATE_HOME="$base/state" \
        XDG_RUNTIME_DIR="$base/runtime" TMPDIR="$tmp/tmp" \
        TEST_CONFIG="$base/zshrc" TEST_LOG="$base/log" TEST_PACKAGES="$packages" BASH_SCRIPT="$base/bash script" \
        EXPECT_PACKAGES="$expect_packages" EXPECT_FZF="$expect_fzf" \
        COMPLETION_DIR="${completion_dir-}" TEST_ASSERT="$tmp/assert.zsh" \
        TEST_ZSH_BIN="$zsh_bin" TEST_MODE="$mode" \
        "$@" > "$base/output" 2> "$base/errors" ||
        fail "${base##*/} $mode: $(cat "$base/errors") (log: $(cat "$base/log"))"
    [ ! -s "$base/errors" ] || fail "${base##*/} $mode stderr: $(cat "$base/errors")"
    [ "$(cat "$base/log")" = "$expected" ] || fail "${base##*/} $mode unexpected order/calls: $(cat "$base/log")"
    printf 'zsh tooling: %s %s ok\n' "${base##*/}" "$mode"
}

# Each actual package layout, plus first-found precedence when all are present.
for layout in homebrew usr-local arch fedora precedence; do
    prepare "$layout"
    case $layout in
    homebrew | precedence)
        root=$packages/opt/homebrew/share
        completion "$root/zsh/site-functions"
        ;;
    usr-local)
        root=$packages/usr/local/share
        completion "$root/zsh/site-functions"
        ;;
    arch)
        root=$packages/usr/share/zsh/plugins
        completion "$packages/usr/share/zsh/site-functions"
        ;;
    fedora)
        root=$packages/usr/share
        completion "$root/zsh/site-functions"
        ;;
    esac
    plugin_pair "$root" "$layout"
    if [ "$layout" = precedence ]; then
        plugin_pair "$packages/usr/local/share" wrong-local
        plugin_pair "$packages/usr/share/zsh/plugins" wrong-arch
        plugin_pair "$packages/usr/share" wrong-fedora
        # Homebrew's extra-completions package, independent of site-functions.
        completion "$packages/opt/homebrew/share/zsh-completions"
    fi
    fzf_stub modern
    run_case -ic "fzf-command
fzf
autosuggestions:$layout
highlighting:$layout" yes yes
    run_case -c '' no no
done

# Old fzf integration layouts, including optional completion file and precedence.
for layout in homebrew arch fedora examples; do
    prepare "legacy-$layout"
    case $layout in
    homebrew) root=$packages/opt/homebrew/opt/fzf/shell ;;
    arch) root=$packages/usr/share/fzf ;;
    fedora) root=$packages/usr/share/fzf/shell ;;
    examples) root=$packages/usr/share/doc/fzf/examples ;;
    esac
    mkdir -p "$root"
    cp "$tmp/integration.zsh" "$root/key-bindings.zsh"
    printf 'print -r -- fzf-completion >> "$TEST_LOG"\n' > "$root/completion.zsh"
    fzf_stub failure
    run_case -ic 'fzf-command
fzf
fzf-completion' no yes
    rm "$root/completion.zsh"
    run_case -ic 'fzf-command
fzf' no yes
done
prepare modern-preferred
mkdir -p "$packages/usr/share/fzf"
printf 'print -r -- wrong-legacy >> "$TEST_LOG"\n' > "$packages/usr/share/fzf/key-bindings.zsh"
fzf_stub modern
run_case -ic 'fzf-command
fzf' no yes
# Interactive without a terminal must skip even an available modern fzf.
prepare non-tty-fzf
fzf_stub modern
run_case -ic '' no no pipe
run_case -lic '' no no pipe
prepare missing-everything
run_case -ic '' no no
run_case -c '' no no
prepare failed-fzf-no-fallback
fzf_stub failure
run_case -ic 'fzf-command' no no
run_case -c '' no no
prepare legacy-without-fzf-command
mkdir -p "$packages/usr/share/fzf"
printf 'print -r -- unexpected-fallback >> "$TEST_LOG"\n' > "$packages/usr/share/fzf/key-bindings.zsh"
run_case -ic '' no no
prepare highlighting-only
plugin_pair "$packages/usr/share" only
rm -r "$packages/usr/share/zsh-autosuggestions"
run_case -ic 'highlighting:only' no no
prepare autosuggestions-only
completion "$packages/usr/share/zsh/site-functions"
plugin_pair "$packages/usr/share" only
rm -r "$packages/usr/share/zsh-syntax-highlighting"
run_case -ic 'autosuggestions:only' yes no
printf 'zsh tooling checks: ok (inert packages, isolated completions, ordering, PTY fzf/widgets, no-TTY guard, missing tools, noninteractive, Bash execution)\n'

#!/bin/sh
# Source-only startup checks in an isolated Zsh home.
set -eu
umask 077
repo=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
zsh_bin=$(command -v zsh)
# shellcheck source=helpers/chezmoi-fixture.sh
. "$repo/tests/helpers/chezmoi-fixture.sh"
fixture_init
fixture_zsh_packages

data='{"chezmoi":{"os":"linux","arch":"amd64"}}'
for target in .zshenv .zprofile .zshrc; do
    cm cat "$tmp/home/$target" > "$tmp/rendered"
    mv "$tmp/rendered" "$tmp/home/$target"
    "$zsh_bin" -f -n "$tmp/home/$target"
done
mkdir -p "$tmp/bin" "$tmp/home/go/bin"
for tool in starship zoxide direnv wt; do
    # The generated mock expands its own arguments and environment.
    # shellcheck disable=SC2016
    printf '#!/bin/sh\nprintf "%%s %%s\\n" "%s" "$*" >> "$TEST_LOG"\nprintf "true\\n"\n' "$tool" > "$tmp/bin/$tool"
    chmod +x "$tmp/bin/$tool"
done
printf 'export LOCAL_SETTINGS=loaded\n' > "$tmp/home/.zshenv.local"
mkdir -p "$tmp/brew/bin"
printf '#!/bin/sh\nexit 99\n' > "$tmp/brew/bin/brew"
chmod +x "$tmp/brew/bin/brew"

for mode in -c -lc -ic -lic; do
    rm -f "$tmp/log"
    # shellcheck disable=SC2016
    env -i HOME="$tmp/home" ZDOTDIR="$tmp/home" PATH="$tmp/bin" TERM=xterm \
        XDG_STATE_HOME="$tmp/state" TEST_LOG="$tmp/log" DOTFILES_HOMEBREW="$tmp/brew" \
        "$zsh_bin" -d "$mode" '
            [[ $EDITOR == nvim && $LOCAL_SETTINGS == loaded ]] || exit 1
            [[ ${path[1]} == "$HOME/.cargo/bin" && ${path[2]} == "$HOME/.local/bin" ]] || exit 1
            [[ ${path[-1]} == "$HOME/go/bin" && ${#path} == ${#${(u)path}} ]] || exit 1
            [[ $PATH != *"/.pi/"* && $PATH != *"/.opencode/"* ]] || exit 1
            [[ -z $OPENCODE_DISABLE_CLAUDE_CODE ]] || exit 1
            original=$PATH
            source "$HOME/.zshenv"
            [[ $PATH == "$original" ]] || exit 1
            if [[ -o interactive ]]; then
                [[ $HISTFILE == "$XDG_STATE_HOME/zsh/history" ]] || exit 1
                (( $+functions[compdef] )) || exit 1
            else
                (( ! $+functions[compdef] )) || exit 1
            fi
        '
    case $mode in
    -ic | -lic)
        test "$(cat "$tmp/log")" = 'starship init zsh
zoxide init zsh
direnv hook zsh
wt config shell init zsh'
        ;;
    *) test ! -e "$tmp/log" ;;
    esac
done

# Drop-ins load in name order before the matching local file; conf.d only interactively.
mkdir -p "$tmp/home/.config/zsh/env.d" "$tmp/home/.config/zsh/conf.d"
printf 'DROPIN_ORDER+=(env-b)\n' > "$tmp/home/.config/zsh/env.d/20-b.zsh"
printf 'DROPIN_ORDER+=(env-a)\n' > "$tmp/home/.config/zsh/env.d/10-a.zsh"
printf 'DROPIN_ORDER+=(rc)\n' > "$tmp/home/.config/zsh/conf.d/10-rc.zsh"
printf 'DROPIN_ORDER+=(local)\n' > "$tmp/home/.zshenv.local"
for mode in -c -ic; do
    # shellcheck disable=SC2016
    env -i HOME="$tmp/home" ZDOTDIR="$tmp/home" PATH="$tmp/bin" TERM=xterm \
        XDG_STATE_HOME="$tmp/state" TEST_LOG="$tmp/log" DOTFILES_HOMEBREW="$tmp/brew" \
        "$zsh_bin" -d "$mode" '
            if [[ -o interactive ]]; then
                [[ "${DROPIN_ORDER[*]}" == "env-a env-b local rc" ]] || exit 1
            else
                [[ "${DROPIN_ORDER[*]}" == "env-a env-b local" ]] || exit 1
            fi
        '
done
rm -r "$tmp/home/.config/zsh"

# Simulate macOS path_helper putting system paths first after .zshenv.
cat > "$tmp/home/.zshenv.local" << 'LOCAL'
(( ++local_hook_calls ))
path=("$HOME/custom/bin" "${path[@]}")
LOCAL
# shellcheck disable=SC2016
env -i HOME="$tmp/home" PATH="$tmp/bin" DOTFILES_HOMEBREW="$tmp/brew" \
    "$zsh_bin" -d -f -lc '
        OSTYPE=darwin
        source "$HOME/.zshenv"
        prior_path=($path)
        path=(/usr/bin /system-extra/bin $path)
        source "$HOME/.zprofile"
        [[ $local_hook_calls == 1 && $path[1] == "$HOME/custom/bin" ]] || exit 1
        [[ "${(j/:/)path}" == "${(j/:/)prior_path}:/usr/bin:/system-extra/bin" ]] || exit 1
        (( ! ${+_dotfiles_login_path} )) || exit 1
    '
printf 'zsh startup checks: ok\n'

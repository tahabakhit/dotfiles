#!/bin/sh
# POSIX keychain helpers, generic aliases and ~/.zshrc.local in rendered startup files.
# Every external command is a logging mock in a disposable home; no real keychain.
# Embedded Zsh and mock scripts expand their own variables, not the test driver's.
# shellcheck disable=SC2016
set -eu
umask 0077
repo=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
zsh_bin=$(command -v zsh)
fail() {
    printf 'FAIL: %s\n' "$*" >&2
    exit 1
}
# shellcheck source=helpers/chezmoi-fixture.sh
. "$repo/tests/helpers/chezmoi-fixture.sh"
fixture_init
fixture_zsh_packages
home=$tmp/render-home
bin=$tmp/bin
mkdir -p "$home" "$bin"
data='{"chezmoi":{"os":"linux","arch":"amd64","hostname":"test-zsh","osRelease":{"id":"cachyos"}},"desktop":false}'
for target in .zshenv .zshrc; do
    fixture_home=$home cm cat "$home/$target" > "$tmp/rendered"
    mv "$tmp/rendered" "$home/$target"
done

for tool in security secret-tool lsof ss git rg du; do
    printf '#!/bin/sh\nprintf "%%s|" %s "$@" >> "$TEST_LOG"\nprintf "\\n" >> "$TEST_LOG"\n' "$tool" > "$bin/$tool"
done
printf '#!/bin/sh\nprintf "fixture-user\\n"\n' > "$bin/id"
printf '#!/bin/sh\nprintf "%%s\\n" "$TEST_UNAME"\n' > "$bin/uname"
# The POSIX keychain helpers deploy to ~/.local/bin on every platform.
for platform in '"os":"linux","arch":"amd64"' '"os":"darwin","arch":"arm64"'; do
    managed=$(data="{\"chezmoi\":{$platform,\"hostname\":\"test-zsh\",\"osRelease\":{\"id\":\"cachyos\"}},\"desktop\":false}" \
        fixture_home=$home cm managed --include=files)
    for helper in secret secret-set; do
        printf '%s\n' "$managed" | grep -qx ".local/bin/$helper" || fail "$helper not deployed for $platform"
    done
done
# The POSIX keychain helpers, as deployed to ~/.local/bin.
for helper in secret secret-set; do
    cp "$repo/dot_local/bin/executable_$helper" "$bin/$helper"
done
ln -s "$(command -v tr)" "$bin/tr"
find "$bin" -type f -exec chmod +x {} +
# No secret-tool and no lsof: the Linux fallbacks.
mkdir -p "$tmp/no-keyring"
for tool in id ss uname tr secret secret-set; do
    ln -s "$bin/$tool" "$tmp/no-keyring/$tool"
done

zsh_run() {
    path_dirs=$1 mode=$2 script=$3
    : > "$tmp/log"
    env -i DOTFILES_HOMEBREW=/nonexistent HOME="$home" ZDOTDIR="$home" PATH="$path_dirs" USER=fixture-user TERM=xterm \
        XDG_STATE_HOME="$tmp/state" TEST_LOG="$tmp/log" TEST_UNAME="${TEST_UNAME:-Linux}" \
        "$zsh_bin" -d "$mode" "$script" > "$tmp/out" 2> "$tmp/err"
}
# Bash and sh do not read .zshenv.
shell_run() {
    shell=$1 path_dirs=$2 uname=$3 script=$4
    : > "$tmp/log"
    env -i DOTFILES_HOMEBREW=/nonexistent HOME="$home" PATH="$path_dirs" USER=fixture-user TEST_LOG="$tmp/log" TEST_UNAME="$uname" \
        "$shell" -c "$script" > "$tmp/out" 2> "$tmp/err"
}
expect_log() {
    [ "$(cat "$tmp/log")" = "$1" ] || fail "$2: got $(cat "$tmp/log")"
}

shells=$(command -v sh)
for shell in bash zsh; do
    ! command -v "$shell" > /dev/null 2>&1 || shells="$shells $(command -v "$shell")"
done
for shell in $shells; do
    shell_run "$shell" "$bin" Darwin 'secret EXAMPLE_API_TOKEN && secret-set EXAMPLE_API_TOKEN' ||
        fail "$shell macOS helpers: $(cat "$tmp/err")"
    expect_log 'security|find-generic-password|-s|example-api-token|-a|fixture-user|-w|
security|add-generic-password|-U|-s|example-api-token|-a|fixture-user|-w|' "$shell macOS Keychain arguments"

    shell_run "$shell" "$bin" Linux 'secret Example_Token && secret-set Example_Token' ||
        fail "$shell Linux helpers: $(cat "$tmp/err")"
    expect_log 'secret-tool|lookup|service|example-token|account|fixture-user|
secret-tool|store|--label=example-token|service|example-token|account|fixture-user|' "$shell Secret Service arguments"
done

# Without USER the account comes from id.
: > "$tmp/log"
env -i PATH="$bin" TEST_LOG="$tmp/log" TEST_UNAME=Darwin /bin/sh -c 'secret X' > /dev/null 2>&1 ||
    fail 'secret without USER'
expect_log 'security|find-generic-password|-s|x|-a|fixture-user|-w|' 'account falls back to id -un'

# Noninteractive Zsh picks them up on PATH.
TEST_UNAME=Darwin zsh_run "$bin" -c 'secret EXAMPLE_API_TOKEN' || fail "zsh -c: $(cat "$tmp/err")"
expect_log 'security|find-generic-password|-s|example-api-token|-a|fixture-user|-w|' 'zsh -c helper'

for helper in secret secret-set; do
    status=0
    shell_run /bin/sh "$tmp/no-keyring" Linux "$helper EXAMPLE" || status=$?
    if [ "$status" != 127 ] || ! grep -q "$helper: secret-tool not found; install libsecret" "$tmp/err"; then
        fail "missing secret-tool must say what to install ($helper)"
    fi
done

for args in '' 'A B' "'x;y'" -w "'a b'" "'../x'" "'é'"; do
    for helper in secret secret-set; do
        status=0
        shell_run "$(command -v bash || command -v sh)" "$bin" Darwin "$helper $args" || status=$?
        if [ "$status" != 2 ] || ! grep -q "usage: $helper NAME" "$tmp/err"; then
            fail "$helper must reject [$args]"
        fi
        [ ! -s "$tmp/log" ] || fail "$helper ran a keychain tool for [$args]"
    done
done

# Interactive aliases resolve to the intended commands on either platform tool.
cat > "$tmp/aliases.zsh" << 'ZSH'
[[ $aliases[..] == 'cd ..' && $aliases[...] == 'cd ../..' && $aliases[g] == git ]] || exit 1
[[ $(path) == ${(F)path} ]] || exit 1
g status
sizeof .
rgs needle
rgf needle
ports
ZSH
zsh_run "$bin" -ic "source $tmp/aliases.zsh" || fail "aliases: $(cat "$tmp/err")"
expect_log 'git|status|
du|-sh|.|
rg|--hidden|--glob|!.git|--smart-case|--fixed-strings|--line-number|needle|
rg|--files-with-matches|--hidden|--glob|!.git|--smart-case|--fixed-strings|needle|
lsof|-nP|-iTCP|-sTCP:LISTEN|' 'alias commands'
zsh_run "$tmp/no-keyring" -ic ports ||
    fail "ports fallback: $(cat "$tmp/err")"
expect_log 'ss|-ltnp|' 'ports without lsof uses ss'

# ~/.zshrc.local is optional, sourced last and never needed for startup.
zsh_run "$bin" -ic 'true' || fail "startup without .zshrc.local: $(cat "$tmp/err")"
[ ! -s "$tmp/err" ] || fail "startup errors without .zshrc.local: $(cat "$tmp/err")"
printf 'local_marker=$+functions[ports]\n' > "$home/.zshrc.local"
zsh_run "$bin" -ic '[[ $local_marker == 1 ]]' || fail '.zshrc.local not sourced after managed definitions'
zsh_run "$bin" -c '[[ -z ${local_marker-} ]]' || fail '.zshrc.local must stay interactive-only'
rm "$home/.zshrc.local"

printf 'shell helper checks: ok (keychain helpers under sh, bash and zsh on both platforms, aliases, ports fallback, local file)\n'

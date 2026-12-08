#!/bin/sh
# Exercise the installation hook with a mock Pi CLI, without npm or live settings.
set -eu
repo=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
# shellcheck source=helpers/chezmoi-fixture.sh
. "$repo/tests/helpers/chezmoi-fixture.sh"
fixture_init
cp -R "$repo/.chezmoiscripts" "$fixture_source/"
export fixture_path="$tmp/bin:$PATH"
export data
mkdir -p "$tmp/bin"
cat > "$tmp/bin/pi" <<'MOCK'
#!/bin/sh
set -eu
case "$1" in
    list) if test -f "$HOME/pi-list"; then cat "$HOME/pi-list"; fi ;;
    install) printf '%s\n' "$*" >> "$HOME/pi-installed" ;;
    *) exit 2 ;;
esac
MOCK
chmod +x "$tmp/bin/pi"

target=.chezmoiscripts/20-install-pi-terminal-ui.sh
preview() {
    cm diff --include=scripts -- "$tmp/home/$target" > "$tmp/preview"
}
apply() {
    cm apply --include=scripts -- "$tmp/home/$target"
}

assert_no_hook() {
    cm diff --include=scripts > "$tmp/preview"
    if grep -q '20-install-pi-terminal-ui' "$tmp/preview"; then
        printf 'Terminal UI hook unexpectedly enabled.\n' >&2
        exit 1
    fi
}
data='{}'
assert_no_hook
mkdir -p "$tmp/home/.pi/agent"
printf '{}\n' > "$tmp/home/.pi/agent/settings.json"
data='{"piTerminalUI":false}'
assert_no_hook

for data in '{}' '{"softwareSetup":false}'; do
    preview
    grep -q 'pi install npm:@tahabakhit/pi-terminal-ui' "$tmp/preview"
done
# The same script must preserve either a legacy local registration or an
# already-pinned npm registration. Give each case a new script state.
for existing in '/previous/dotfiles/pi-terminal' 'npm:@tahabakhit/pi-terminal-ui@0.1.0'; do
    printf 'User packages:\n  %s\n' "$existing" > "$tmp/home/pi-list"
    apply
    test ! -e "$tmp/home/pi-installed"
    rm -f "$tmp/state/chezmoi.boltdb"
done
printf 'User packages:\n  npm:@narumitw/pi-usage\n' > "$tmp/home/pi-list"
apply
apply
printf 'install npm:@tahabakhit/pi-terminal-ui\n' | cmp - "$tmp/home/pi-installed"
printf '{}\n' | cmp - "$tmp/home/.pi/agent/settings.json"
printf 'Pi Terminal UI default install: ok\n'

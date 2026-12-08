#!/bin/sh
# Verify portable configuration and agent configuration boundaries.
set -eu
repo=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
# shellcheck source=helpers/chezmoi-fixture.sh
. "$repo/tests/helpers/chezmoi-fixture.sh"
fixture_init
export data

for source_entry in .chezmoiexternal.toml .chezmoiremove .chezmoi.toml.tmpl; do
    test ! -e "$repo/$source_entry"
done
if find "$repo"/dot_* "$repo"/private_dot_* \( -name 'run_*' -o -name 'modify_*' \
    -o -name 'remove_*' -o -name 'exact_*' \) -print | grep -q .; then
    printf 'Unexpected script or destructive source entry.\n' >&2
    exit 1
fi

cat > "$tmp/expected-unsorted" << 'TARGETS'
.config/gh/config.yml
.config/ghostty/config.ghostty
.config/starship.toml
.config/tmux/tmux.conf
.config/yazi/theme.toml
.config/yazi/yazi.toml
.gitconfig
.local/bin/secret
.local/bin/secret-set
.zprofile
.zshenv
.zshrc
TARGETS
LC_ALL=C sort "$tmp/expected-unsorted" > "$tmp/expected"

for platform in 'linux amd64' 'linux arm64' 'darwin arm64' 'darwin amd64'; do
    # Split the two words of the fixed platform fixtures.
    # shellcheck disable=SC2086
    set -- $platform
    data=$(printf '{"chezmoi":{"os":"%s","arch":"%s","hostname":"portable-fixture"}}' "$1" "$2")
    cm managed --include=files --exclude=externals --path-style=relative | LC_ALL=C sort > "$tmp/actual"
    diff -u "$tmp/expected" "$tmp/actual"
    cm managed --exclude=scripts --path-style=relative > "$tmp/managed"
    if grep -E '^(agents|scripts|systems|\.codex|\.claude|\.copilot|\.dsh|\.pi)(/|$)' "$tmp/managed"; then
        printf 'Managed an uninitialized client or a source-only directory.\n' >&2
        exit 1
    fi
    cm status --exclude=scripts,externals --path-style=relative > "$tmp/status"
    awk 'substr($0, 2, 1) ~ /[DR]/ { print; invalid=1 } END { exit invalid }' "$tmp/status"
    while IFS= read -r target; do
        cm cat -- "$tmp/home/$target" > "$tmp/rendered"
        test -s "$tmp/rendered"
    done < "$tmp/actual"
done
# Local mise settings stay outside chezmoi.
mkdir -p "$tmp/home/.config/mise"
printf '[tools]\n' > "$tmp/home/.config/mise/config.toml"
cm apply --exclude=scripts,externals --no-tty --less-interactive -- "$tmp/home/.config"
printf '[tools]\n' | cmp - "$tmp/home/.config/mise/config.toml"

printf 'portable targets: ok\n'

git_config=$tmp/home/.gitconfig
printf '[core]\n    hooksPath = ~/local-hooks\n' > "$git_config"
if cm apply --exclude=scripts,externals --no-tty --less-interactive --error-on-conflict -- "$git_config" </dev/null; then
    printf 'Unreviewed first Git config apply succeeded.\n' >&2
    exit 1
fi
printf 'skip\n' | cm apply --exclude=scripts,externals --no-tty --less-interactive -- "$git_config"
grep -q 'hooksPath = ~/local-hooks' "$git_config"
mv "$git_config" "$tmp/original-gitconfig"
cm apply --exclude=scripts,externals --no-tty --less-interactive --error-on-conflict -- "$git_config"
cm verify --exclude=scripts,externals -- "$git_config"
printf 'first-adoption protection: ok\n'

# Git must see no supplied identity until the owner adds a local include.
git_value() {
    HOME=$tmp/home XDG_CONFIG_HOME=$tmp/config GIT_CONFIG_NOSYSTEM=1 \
        git config --file "$git_config" --includes --get "$1"
}
for key in user.name user.email; do
    if git_value "$key"; then
        printf 'Managed Git config supplied %s.\n' "$key" >&2
        exit 1
    fi
done
local_git=$tmp/home/.config/git/local.gitconfig
mkdir -p "$(dirname "$local_git")"
printf '[user]\n    name = Fixture User\n    email = fixture@example.org\n' > "$tmp/local-git-expected"
cp "$tmp/local-git-expected" "$local_git"
cm apply --exclude=scripts,externals --error-on-conflict -- "$git_config"
cmp "$tmp/local-git-expected" "$local_git"
test "$(git_value user.name)" = 'Fixture User'
test "$(git_value user.email)" = 'fixture@example.org'
printf 'machine-local Git identity: ok\n'

# Former managed harnesses and local skills must survive an apply untouched.
set -- .claude/CLAUDE.md .codex/AGENTS.md .codex/hooks.json \
    .copilot/copilot-instructions.md .dsh/AGENTS.md .dsh/cordis.patch.yml \
    .config/opencode/AGENTS.md .agents/AGENTS.md .agents/AGENTS.local.md \
    .agents/instructions.local.md .agents/skills/linux/SKILL.md
for target do
    mkdir -p "$tmp/home/${target%/*}"
    printf 'Local %s\n' "$target" > "$tmp/home/$target"
done
cm managed --exclude=scripts --path-style=relative > "$tmp/managed"
if grep -Eq '^\.(agents|claude|codex|copilot|dsh)(/|$)' "$tmp/managed"; then
    printf 'Chezmoi managed a non-Pi harness or shared harness home.\n' >&2
    exit 1
fi
cm apply --exclude=scripts,externals --error-on-conflict
for target do
    printf 'Local %s\n' "$target" | cmp - "$tmp/home/$target"
done
cm verify --exclude=scripts,externals
printf 'Non-Pi harness files and local skills are untouched: ok\n'

# Pi owns settings and sessions. Chezmoi renders instructions and links provider files.
pi_source=$fixture_source/agents/interactive/pi/config/profile
pi_home=$tmp/home/.pi/agent
mkdir -p "$pi_home/sessions"
printf '{"fixture":true}\n' > "$pi_home/settings.json"
printf 'Session fixture\n' > "$pi_home/sessions/fixture"
printf 'Local Pi instructions\n' > "$pi_home/AGENTS.override.md"
set -- "$pi_home/AGENTS.md" "$pi_home/CODEX.md" "$pi_home/CLAUDE.md" "$pi_home/agent-guidance.json"
cm apply --exclude=scripts,externals --error-on-conflict -- "$@"
grep -Fxq '# Shared working conventions' "$pi_home/AGENTS.md"
grep -Fxq '## Pi' "$pi_home/AGENTS.md"
grep -Fxq 'Local .agents/instructions.local.md' "$pi_home/AGENTS.md"
grep -Fxq 'Local .agents/AGENTS.local.md' "$pi_home/AGENTS.md"
for file in CODEX.md CLAUDE.md agent-guidance.json; do
    test "$(readlink "$pi_home/$file")" = "$pi_source/$file"
    cmp "$pi_source/$file" "$pi_home/$file"
done
cm verify --exclude=scripts,externals -- "$@"
cm diff --exclude=scripts,externals -- "$@" > "$tmp/pi-second-diff"
test ! -s "$tmp/pi-second-diff"
grep -Fxq '{"fixture":true}' "$pi_home/settings.json"
grep -Fxq 'Session fixture' "$pi_home/sessions/fixture"
printf 'Pi global instructions and provider links: ok\n'
printf 'Local Pi instructions\n' | cmp - "$pi_home/AGENTS.override.md"

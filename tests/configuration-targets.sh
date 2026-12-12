#!/bin/sh
# Verify portable configuration and agent configuration boundaries.
set -eu
repo=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
# shellcheck source=helpers/chezmoi-fixture.sh
. "$repo/tests/helpers/chezmoi-fixture.sh"
fixture_init
export data

for source_entry in .chezmoiexternal.toml .chezmoiremove; do
    test ! -e "$repo/$source_entry"
done
if find "$repo"/dot_* "$repo"/private_dot_* \( -name 'run_*' -o -name 'modify_*' \
    -o -name 'remove_*' -o -name 'exact_*' \) -print | grep -q .; then
    printf 'Unexpected script or destructive source entry.\n' >&2
    exit 1
fi

cat > "$tmp/expected-unsorted" << 'TARGETS'
.config/ccstatusline/settings.json
.config/gh/config.yml
.config/ghostty/config.ghostty
.config/git/pre-commit-checks
.config/moshi/config.toml
.config/rex/init.lua
.config/rex/projects.lua
.config/starship.toml
.config/tmux/tmux.conf
.config/yazi/init.lua
.config/yazi/keymap.toml
.config/yazi/plugins/PROVENANCE.md
.config/yazi/plugins/full-border.yazi/LICENSE
.config/yazi/plugins/full-border.yazi/main.lua
.config/yazi/plugins/git.yazi/LICENSE
.config/yazi/plugins/git.yazi/main.lua
.config/yazi/plugins/git.yazi/types.lua
.config/yazi/theme.toml
.config/worktrunk/config.toml
.config/yazi/yazi.toml
.gitconfig
.local/bin/secret
.local/bin/secret-set
.pi/agent/AGENTS.md
.pi/agent/agents/general-purpose.toml
.pi/agent/agents/explore.toml
.pi/agent/agents/implement.toml
.pi/agent/agents/review.toml
.pi/agent/agents/architect.toml
.pi/agent/agents/test.toml
.pi/agent/agents/research.toml
.pi/agent/orchestrators/task-branch.toml
.zprofile
.zshenv
.zshrc
TARGETS
cat > "$tmp/expected-darwin-extra" << 'TARGETS'
Library/Application Support/com.mitchellh.ghostty/config.ghostty
.local/bin/ghostty
.local/bin/jb-ghostty
.local/bin/jb-ghostty-claude
Library/Application Support/Code/User/keybindings.json
Library/Application Support/Code/User/settings.json
Library/Application Support/com.nuebling.mac-mouse-fix/config.plist
Library/Application Support/com.pais.handy/settings_store.json
TARGETS

for platform in 'linux amd64' 'linux arm64' 'darwin arm64' 'darwin amd64'; do
    # Split the two words of the fixed platform fixtures.
    # shellcheck disable=SC2086
    set -- $platform
    data=$(printf '{"chezmoi":{"os":"%s","arch":"%s","hostname":"portable-fixture"}}' "$1" "$2")
    if [ "$1" = darwin ]; then
        cat "$tmp/expected-unsorted" "$tmp/expected-darwin-extra"
    else
        cat "$tmp/expected-unsorted"
    fi | LC_ALL=C sort > "$tmp/expected"
    cm managed --include=files --exclude=externals --path-style=relative | LC_ALL=C sort > "$tmp/actual"
    diff -u "$tmp/expected" "$tmp/actual"
    cm managed --exclude=scripts --path-style=relative > "$tmp/managed"
    if grep -E '^(agents|scripts|systems|\.codex|\.claude|\.copilot|\.dsh)(/|$)' "$tmp/managed"; then
        printf 'Managed a non-Pi client or a source-only directory.\n' >&2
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

# chezmoi init answers render identity, signing and credential helpers.
saved_data=$data
data='{"chezmoi":{"os":"darwin","arch":"arm64","hostname":"portable-fixture"},"gitName":"Answer User","gitEmail":"answer@example.org","gitSigningKey":"ssh-ed25519 AAAAfixture","gitHubHosts":"git.example.org"}'
cm cat -- "$git_config" > "$tmp/answered-gitconfig"
answer_value() {
    GIT_CONFIG_NOSYSTEM=1 git config --file "$tmp/answered-gitconfig" --get "$1"
}
test "$(answer_value user.name)" = 'Answer User'
test "$(answer_value user.email)" = 'answer@example.org'
test "$(answer_value user.signingkey)" = 'ssh-ed25519 AAAAfixture'
test "$(answer_value gpg.format)" = ssh
test "$(answer_value commit.gpgsign)" = true
answer_value gpg.ssh.program | grep -q '/1Password.app/'
for host in github.com gist.github.com git.example.org; do
    GIT_CONFIG_NOSYSTEM=1 git config --file "$tmp/answered-gitconfig" --get-all "credential.https://$host.helper" |
        grep -q 'auth git-credential$'
done
cm managed --include=files --path-style=relative | grep -Fxq .config/git/allowed_signers
test "$(cm cat -- "$tmp/home/.config/git/allowed_signers")" = 'answer@example.org namespaces="git" ssh-ed25519 AAAAfixture'
data='{"chezmoi":{"os":"linux","arch":"amd64","hostname":"portable-fixture"},"gitSigningKey":"ssh-ed25519 AAAAfixture"}'
cm cat -- "$git_config" | grep -q 'program = /opt/1Password/op-ssh-sign'
data=$saved_data
if cm managed --include=files --path-style=relative | grep -Fxq .config/git/allowed_signers; then
    printf 'Rendered allowed_signers without a signing key.\n' >&2
    exit 1
fi
data='{"chezmoi":{"os":"linux","arch":"amd64","hostname":"portable-fixture"},"gitName":"Jane \"JJ\" Doe # Work \\ x","gitEmail":"jane;doe@example.org"}'
cm cat -- "$git_config" > "$tmp/answered-gitconfig"
test "$(answer_value user.name)" = 'Jane "JJ" Doe # Work \ x'
test "$(answer_value user.email)" = 'jane;doe@example.org'
data=$saved_data
printf 'init answers in Git config: ok\n'

# The opt-in pre-commit check runs only a command from the repository's local config.
check_repo=$tmp/check-repo
git init -q "$check_repo"
cm cat -- "$tmp/home/.config/git/pre-commit-checks" > "$tmp/pre-commit-checks"
(cd "$check_repo" && sh "$tmp/pre-commit-checks")
git -C "$check_repo" config --local hooks.preCommitCommand 'exit 3'
if (cd "$check_repo" && sh "$tmp/pre-commit-checks" 2>/dev/null); then
    printf 'Failing opt-in pre-commit command was ignored.\n' >&2
    exit 1
fi
printf 'opt-in pre-commit check: ok\n'

# End to end through Git's config-based hook, where the installed Git supports it.
probe=$tmp/hook-probe
git init -q "$probe"
git -C "$probe" config hook.probe.event pre-commit
git -C "$probe" config hook.probe.command 'exit 3'
hook_status=0
(cd "$probe" && git hook run pre-commit > /dev/null 2>&1) || hook_status=$?
if [ "$hook_status" -eq 3 ]; then
    hook_home=$tmp/hook-home
    mkdir -p "$hook_home/.config/git"
    cm cat -- "$git_config" > "$hook_home/.gitconfig"
    cp "$tmp/pre-commit-checks" "$hook_home/.config/git/pre-commit-checks"
    chmod +x "$hook_home/.config/git/pre-commit-checks"
    clean_repo=$tmp/clean-repo
    git init -q "$clean_repo"
    # Exit 0 proves the global hook exists and ran; a missing hook fails.
    (cd "$clean_repo" && HOME=$hook_home XDG_CONFIG_HOME=$hook_home/.config GIT_CONFIG_NOSYSTEM=1 \
        git hook run pre-commit)
    if (cd "$check_repo" && HOME=$hook_home XDG_CONFIG_HOME=$hook_home/.config GIT_CONFIG_NOSYSTEM=1 \
        git hook run pre-commit > /dev/null 2>&1); then
        printf 'Global hook did not run the failing opt-in command.\n' >&2
        exit 1
    fi
    printf 'config-based hook end to end: ok\n'
else
    printf 'config-based hook end to end: skipped (%s ignores config-based hooks)\n' "$(git --version)"
fi

# Worktree root and 1Password agent key order come from init answers.
saved_data=$data
cm cat -- "$tmp/home/.config/worktrunk/config.toml" |
    grep -Fxq 'worktree-path = "~/dev/.worktrees/{{ remote_repo }}/{{ branch | sanitize }}"'
if cm managed --include=files --path-style=relative | grep -q '^\.config/1Password/'; then
    printf 'Rendered the 1Password agent config without an answer.\n' >&2
    exit 1
fi
data='{"chezmoi":{"os":"darwin","arch":"arm64","hostname":"portable-fixture"},"worktreeRoot":"~/src/.wt","opSshAgentKeys":"Private/Signing Key; Shared"}'
cm cat -- "$tmp/home/.config/worktrunk/config.toml" |
    grep -Fxq 'worktree-path = "~/src/.wt/{{ remote_repo }}/{{ branch | sanitize }}"'
cm cat -- "$tmp/home/.config/1Password/ssh/agent.toml" | grep -v '^#' | grep . > "$tmp/agent"
printf '%s\n' '[[ssh-keys]]' 'item = "Signing Key"' 'vault = "Private"' '[[ssh-keys]]' 'vault = "Shared"' |
    diff -u - "$tmp/agent"
data=$saved_data
printf 'init answers in app configs: ok\n'

# macOS scripts render only for a darwin home destination; all parse.
for script in 30-macos-defaults.sh 31-app-prefs.sh 32-vscode-extensions.sh 40-cli-tools.sh; do
    data='{"chezmoi":{"os":"darwin","arch":"arm64","hostname":"portable-fixture"}}'
    cp -R "$repo/.chezmoiscripts" "$fixture_source/"
    cm cat -- "$tmp/home/.chezmoiscripts/$script" > "$tmp/script"
    test -s "$tmp/script"
    sh -n "$tmp/script"
    if [ "$script" != 40-cli-tools.sh ]; then
        data='{"chezmoi":{"os":"linux","arch":"amd64","hostname":"portable-fixture"}}'
        test -z "$(cm cat -- "$tmp/home/.chezmoiscripts/$script")"
    fi
done
data='{"chezmoi":{"os":"linux","arch":"amd64","hostname":"portable-fixture"},"softwareSetup":false}'
test -z "$(cm cat -- "$tmp/home/.chezmoiscripts/40-cli-tools.sh")"
cm cat -- "$tmp/home/.chezmoiscripts/50-git-hooks-check.sh" > "$tmp/script"
sh -n "$tmp/script"
sh "$tmp/script"
rm -r "$fixture_source/.chezmoiscripts"
data=$saved_data
printf 'workstation scripts: ok\n'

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

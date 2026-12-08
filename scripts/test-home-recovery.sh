#!/usr/bin/env bash
set -euo pipefail
umask 077

fail() {
    printf 'Home recovery fixture failed: %s\n' "$1" >&2
    exit 1
}

installed_binary() {
    local executable
    executable=$(type -P "$1") || fail "$1 is required"
    if [[ $executable == */mise/shims/* ]]; then
        executable=$(mise which "$1") || fail "$1 must already be installed"
    fi
    [[ $executable == /* && -x $executable ]] || fail "$1 must resolve to an installed program"
    printf '%s\n' "$executable"
}

helper=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/home-recovery.sh
[[ -r $helper ]] || fail 'missing home-recovery.sh'
platform=$(uname -s)
case "$platform" in
    Linux | Darwin) ;;
    *) fail "unsupported platform $platform" ;;
esac

fixture=$(mktemp -d /tmp/dari-home-recovery-test.XXXXXXXX)
trap 'rm -rf -- "$fixture"' EXIT
fixture=$(cd "$fixture" && pwd -P)
mkdir "$fixture/bin"
for tool in restic jq; do
    executable=$(installed_binary "$tool")
    ln -s "$executable" "$fixture/bin/$tool"
done

local_env() {
    env -i PATH="$fixture/bin:$PATH" LC_ALL=C HOME="$work/home" TMPDIR="$work/tmp" \
        RESTIC_REPOSITORY_FILE="$work/repository-file" \
        RESTIC_PASSWORD_COMMAND='/usr/bin/printf fixture-passphrase' \
        RESTIC_CACHE_DIR="$work/restic-cache" "$@"
}

run() {
    local_env env DARI_HOME_RESTIC_REPOSITORY_ID="$expected_repository_id" bash "$helper" "$@"
}

reject() {
    local label=$1
    shift
    if run "$@" >"$work/rejected.stdout" 2>"$work/rejected.stderr"; then
        fail "$label unexpectedly succeeded"
    fi
    [[ ! -s $work/rejected.stdout ]] || fail "$label returned a success path"
}

basic_metadata() {
    if [[ $platform == Darwin ]]; then
        stat -f '%Lp %u %g' "$1"
    else
        stat -c '%a %u %g' -- "$1"
    fi
}

read_xattr() {
    if [[ $platform == Darwin ]]; then
        xattr -p com.dari.home-fixture "$1"
    else
        getfattr --absolute-names --only-values -n user.dari-home-fixture -- "$1"
    fi
}

exercise() {
    local host=$1 relative_home=$2 path_prefix=${2%/*}
    local work=$fixture/$host
    local source_root=$work/source source_home=$work/source/$relative_home
    local baseline_root=$work/held-out-source baseline_home=$work/held-out-source/$relative_home
    local sample='.config/test-agent/state.json' worktree='dari/.worktrees/draft/work.txt'
    local excluded='.cache/excluded' adjacent='.cache/adjacent'
    local backup_result receipt backup_id later_result later_id restore_result restored
    local item before after partial_id stored_id
    local expected_repository_id=''
    local xattr_set=false acl_set=false acl_uid=65534

    mkdir -p "$work/home" "$work/tmp" "$work/results" "$work/scratch" \
        "$work/mismatched" "$work/insecure" "$work/partial" \
        "$source_home/${sample%/*}" "$source_home/${worktree%/*}" "$source_home/.cache" \
        "$source_root/$path_prefix/wrong-fixture-owner"
    chmod 0755 "$work/insecure"
    printf '%s\n' "$work/repository" >"$work/repository-file"
    printf '%s\n' "$source_home/$excluded" >"$work/excludes"
    printf '%s\n' '{"stage":"first"}' >"$source_home/$sample"
    printf 'local-only draft\n' >"$source_home/$worktree"
    printf 'adjacent cache data\n' >"$source_home/$adjacent"
    printf 'exclude exactly this file\n' >"$source_home/$excluded"
    chmod 0750 "$source_home/$worktree"
    ln -s "${sample##*/}" "$source_home/${sample%/*}/current"

    if [[ $platform == Darwin ]]; then
        if command -v xattr >/dev/null && xattr -w com.dari.home-fixture 'fixture value' "$source_home/$worktree"; then
            xattr_set=true
        fi
    else
        if command -v setfattr >/dev/null && command -v getfattr >/dev/null &&
            setfattr -n user.dari-home-fixture -v 'fixture value' -- "$source_home/$worktree"; then
            xattr_set=true
        fi
        if [[ $(id -u) == "$acl_uid" ]]; then
            acl_uid=65533
        fi
        if command -v setfacl >/dev/null && command -v getfacl >/dev/null &&
            setfacl -m "u:$acl_uid:r--" -- "$source_home/$worktree"; then
            acl_set=true
        fi
    fi

    local_env restic init >"$work/init.log" 2>&1 || fail "$host repository initialization"
    reject "$host missing backup repository ID" backup \
        "$host" "$source_root" "$relative_home" "$work/excludes" "$work/results"
    expected_repository_id=$(local_env restic cat config | local_env jq -er '.id')
    printf '%s\n' "$work/other-repository" >"$work/repository-file"
    local_env restic init >"$work/other-init.log" 2>&1 || fail "$host second repository initialization"
    reject "$host wrong backup repository" backup \
        "$host" "$source_root" "$relative_home" "$work/excludes" "$work/results"
    awk '/Repository ID does not match the approved recovery record/ { found = 1 } END { exit !found }' "$work/rejected.stderr" ||
        fail "$host missing backup repository identity validation"
    local_env restic snapshots --json | local_env jq -e 'length == 0' >/dev/null ||
        fail "$host backup wrote to the other repository"
    printf '%s\n' '../repository' >"$work/repository-file"
    backup_result=$(run backup "$host" "$source_root" "$relative_home" "$work/excludes" "$work/results")
    printf '%s\n' "$work/repository" >"$work/repository-file"
    receipt=$backup_result/backup-receipt.json
    [[ $(local_env jq -er '.repository_id' "$receipt") == "$expected_repository_id" ]] ||
        fail "$host backup receipt repository ID"
    [[ -z $(find "$work/results" -name 'repository-locator.*' -print) ]] ||
        fail "$host temporary repository locator was retained"
    backup_id=$(local_env jq -er '.snapshot_id' "$receipt")
    [[ $backup_id =~ ^[a-f0-9]{64}$ ]] || fail "$host first full snapshot ID"
    [[ -f $backup_result/backup.jsonl && -f $backup_result/backup.stderr ]] || fail "$host backup record"

    printf '%s\n' '{"stage":"second"}' >"$source_home/$sample"
    later_result=$(run backup "$host" "$source_root" "$relative_home" "$work/excludes" "$work/results")
    later_id=$(local_env jq -er '.snapshot_id' "$later_result/backup-receipt.json")
    [[ $later_id =~ ^[a-f0-9]{64}$ && $later_id != "$backup_id" ]] || fail "$host distinct second snapshot ID"
    local_env restic check --read-data >"$work/check.log" 2>&1 || fail "$host repository data check"

    reject "$host unexpected snapshot home" restore \
        "$host" "$source_root" "$path_prefix/wrong-fixture-owner" "$receipt" "$work/mismatched"
    reject "$host public scratch parent" restore \
        "$host" "$source_root" "$relative_home" "$receipt" "$work/insecure"
    reject "$host empty source root" restore \
        "$host" "" "$relative_home" "$receipt" "$work/mismatched"
    [[ $(cat "$work/rejected.stderr") == 'Use an absolute source root.' ]] || fail "$host missing source validation"
    local_env jq '.repository_id = ("0" * 64)' "$receipt" >"$work/incorrect-repository-receipt"
    reject "$host unexpected repository ID" restore \
        "$host" "$source_root" "$relative_home" "$work/incorrect-repository-receipt" "$work/mismatched"
    awk '/Repository ID does not match/ { found = 1 } END { exit !found }' "$work/rejected.stderr" ||
        fail "$host missing repository identity validation"
    [[ -z $(find "$work/mismatched" "$work/insecure" -name restore -print) ]] || fail "$host rejected restore created a target"

    mv "$source_root" "$baseline_root"
    cp "$receipt" "$work/transferred-receipt"
    restore_result=$(run restore "$host" "$source_root" "$relative_home" "$work/transferred-receipt" "$work/scratch")
    restored=$restore_result/restore/$relative_home
    printf '%s\n' '{"stage":"first"}' >"$work/expected-state"
    cmp -s "$work/expected-state" "$restored/$sample" || fail "$host pinned first snapshot contents"
    for item in "$worktree" "$adjacent"; do
        cmp -s "$baseline_home/$item" "$restored/$item" || fail "$host file contents at $item"
    done
    [[ ! -e $restored/$excluded && ! -L $restored/$excluded ]] || fail "$host excluded file was restored"
    item=${sample%/*}/current
    [[ -L $restored/$item && $(readlink "$restored/$item") == "${sample##*/}" ]] || fail "$host symlink target"
    for item in "$worktree" "${sample%/*}" "${sample%/*}/current"; do
        before=$(basic_metadata "$baseline_home/$item")
        after=$(basic_metadata "$restored/$item")
        [[ $before == "$after" ]] || fail "$host mode or numeric ownership at $item"
    done

    if $xattr_set; then
        before=$(read_xattr "$baseline_home/$worktree")
        after=$(read_xattr "$restored/$worktree")
        [[ $before == 'fixture value' && $after == "$before" ]] || fail "$host extended attribute contents"
        printf '%s: %s extended attribute passed\n' "$host" "$platform"
    else
        printf '%s: %s extended attribute unavailable in local fixture\n' "$host" "$platform"
    fi
    if $acl_set; then
        before=$(getfacl -cnp -- "$baseline_home/$worktree")
        after=$(getfacl -cnp -- "$restored/$worktree")
        [[ $before == *"user:$acl_uid:r--"* && $after == "$before" ]] || fail "$host Linux POSIX ACL"
        printf '%s: Linux POSIX ACL passed\n' "$host"
    else
        printf '%s: Linux POSIX ACL unavailable in %s fixture\n' "$host" "$platform"
    fi

    mv "$baseline_root" "$source_root"
    printf 'deliberately unreadable fixture\n' >"$source_home/unreadable"
    chmod 000 "$source_home/unreadable"
    if [[ -r $source_home/unreadable ]]; then
        printf '%s: partial-backup check skipped because fixture account can read mode 000 files\n' "$host"
    else
        reject "$host unreadable backup source" backup \
            "$host" "$source_root" "$relative_home" "$work/excludes" "$work/partial"
        awk '/Backup exited 3\./ { found = 1 } END { exit !found }' "$work/rejected.stderr" ||
            fail "$host did not report a partial restic backup"
        [[ -z $(find "$work/partial" -name backup-receipt.json -print) ]] || fail "$host partial snapshot receipt"
        partial_id=$(local_env jq -er 'select(.message_type == "summary") | .snapshot_id' \
            "$work"/partial/backup.*/backup.jsonl)
        [[ $partial_id =~ ^[a-f0-9]{64}$ ]] || fail "$host partial backup did not report a full ID"
        stored_id=$(local_env restic snapshots --json "$partial_id" |
            local_env jq -er 'select(length == 1) | .[0].id')
        [[ $stored_id == "$partial_id" ]] || fail "$host partial snapshot does not exist in the repository"
        reject "$host raw partial snapshot ID" restore \
            "$host" "$source_root" "$relative_home" "$partial_id" "$work/partial"
        printf '%s\n' "$partial_id" >"$work/copied-partial-id"
        reject "$host privately copied partial snapshot ID" restore \
            "$host" "$source_root" "$relative_home" "$work/copied-partial-id" "$work/partial"
        [[ -z $(find "$work/partial" -name restore -print) ]] || fail "$host partial restore created a target"
        printf '%s: partial snapshot exists and cannot be restored without a successful backup receipt\n' "$host"
    fi

    printf '%s: synthetic %s layout passed on %s\n' "$host" "$path_prefix" "$platform"
}

"$fixture/bin/restic" version
exercise mac-mini-m4 Users/fixture-owner
exercise pc-cachyos home/fixture-owner

#!/usr/bin/env bash
set -euo pipefail
umask 077

fail() {
  printf '%s\n' "$*" >&2
  exit 1
}

usage() {
  cat >&2 <<'EOF'
Usage:
  bash scripts/home-recovery.sh backup HOST SOURCE_ROOT RELATIVE_HOME EXCLUDE_FILE PRIVATE_RESULT_PARENT
  bash scripts/home-recovery.sh restore HOST SOURCE_ROOT RELATIVE_HOME BACKUP_RECEIPT PRIVATE_SCRATCH_PARENT

Set RESTIC_REPOSITORY_FILE and RESTIC_PASSWORD_COMMAND for the approved repository.
For backup, set DARI_HOME_RESTIC_REPOSITORY_ID to the ID in the approved recovery record.
For an SSH rclone transport, set DARI_HOME_RESTIC_RCLONE_PROGRAM.
EOF
  exit 2
}

[[ $# -eq 6 ]] || usage
operation=$1
host=$2
source_root=$3
relative_home=$4
input=$5
private_parent=$6
tag=dari-home-recovery

case "$operation" in
  backup|restore) ;;
  *) usage ;;
esac
case "$host" in
  mac-mini-m4) home_prefix=Users ;;
  pc-cachyos) home_prefix=home ;;
  *) fail "Unknown workstation: $host" ;;
esac
[[ "$relative_home" == "$home_prefix/"* ]] || fail "Use $home_prefix/<owner> for $host."
owner=${relative_home#*/}
[[ "$owner" =~ ^[[:alnum:]_.-]+$ && "$owner" != . && "$owner" != .. ]] ||
  fail "Use a single home directory name."

[[ "$source_root" == /* ]] || fail "Use an absolute source root."
if [[ "$source_root" != / ]]; then
  case "$source_root/" in
    *//*|*/./*|*/../*) fail "Use the physical absolute source root." ;;
  esac
fi
source_home="${source_root%/}/$relative_home"

[[ "$private_parent" == /* && -d "$private_parent" && -O "$private_parent" ]] ||
  fail "Use an existing private absolute directory owned by the recovery account."
[[ "$(cd -- "$private_parent" && pwd -P)" == "$private_parent" ]] ||
  fail "Use the physical path to the private directory."
case "$(uname -s)" in
  Darwin) mode_args=(-f '%Lp') ;;
  Linux) mode_args=(-c '%a') ;;
  *) fail "Use macOS or Linux." ;;
esac
[[ "$(stat "${mode_args[@]}" "$private_parent")" == 700 ]] ||
  fail "The private directory must have mode 700."

live_home=$(cd -- "${HOME:?Set HOME to the recovery account home.}" && pwd -P)
for protected_home in "$live_home" "$source_home" "/$relative_home"; do
  case "$private_parent/" in
    "$protected_home/"*) fail "Choose a private directory outside the home being protected." ;;
  esac
done

[[ -z "${RESTIC_REPOSITORY+x}${RESTIC_PASSWORD+x}${RESTIC_PASSWORD_FILE+x}" ]] ||
  fail "Unset RESTIC_REPOSITORY, RESTIC_PASSWORD, and RESTIC_PASSWORD_FILE."
repository_file=${RESTIC_REPOSITORY_FILE:-}
[[ "$repository_file" == /* && -f "$repository_file" && -r "$repository_file" ]] ||
  fail "Set RESTIC_REPOSITORY_FILE to the absolute path of the approved repository locator."
[[ -n "${RESTIC_PASSWORD_COMMAND:-}" ]] || fail "Set the approved RESTIC_PASSWORD_COMMAND."

restic_args=(--repository-file "$repository_file")
if [[ -n "${DARI_HOME_RESTIC_RCLONE_PROGRAM:-}" ]]; then
  restic_args+=(-o "rclone.program=$DARI_HOME_RESTIC_RCLONE_PROGRAM")
fi

read_repository_id() {
  restic "${restic_args[@]}" cat config |
    jq -er '.id | strings | select(test("^[a-f0-9]{64}$"))'
}

if [[ "$operation" == backup ]]; then
  expected_repository_id=${DARI_HOME_RESTIC_REPOSITORY_ID:-}
  [[ "$expected_repository_id" =~ ^[a-f0-9]{64}$ ]] ||
    fail "Set DARI_HOME_RESTIC_REPOSITORY_ID to the full ID in the approved recovery record."
  [[ -d "$source_home" && "$(cd -- "$source_home" && pwd -P)" == "$source_home" ]] ||
    fail "The backup home must exist at the physical source path."
  [[ "$input" == /* && -f "$input" && -r "$input" ]] ||
    fail "Use an absolute path to the reviewed exclusions file."

  result=$(mktemp -d "$private_parent/backup.XXXXXXXX")
  # Open the same locator for the ID check and backup, even if the input file changes.
  locator=$(mktemp "$result/repository-locator.XXXXXXXX")
  trap 'rm -f -- "$locator"' EXIT
  cat -- "$repository_file" >"$locator"
  restic_args[1]=$locator
  if ! repository_id=$(cd -P -- "$source_root" && read_repository_id 2>"$result/repository.stderr"); then
    fail "Could not read the repository ID. Review the private logs in $result."
  fi
  [[ "$repository_id" == "$expected_repository_id" ]] ||
    fail "Repository ID does not match the approved recovery record. Review $result."
  if (
    cd -P -- "$source_root" &&
      exec restic "${restic_args[@]}" --json backup --host "$host" --tag "$tag" \
        --one-file-system --exclude-file "$input" -- "$relative_home"
  ) >"$result/backup.jsonl" 2>"$result/backup.stderr"; then
    snapshot_id=$(jq -r 'select(.message_type == "summary") | .snapshot_id' "$result/backup.jsonl")
  else
    status=$?
    fail "Backup exited $status. Review the private logs in $result."
  fi
  [[ "$snapshot_id" =~ ^[a-f0-9]{64}$ ]] ||
    fail "Backup did not return one full snapshot ID. Review the private logs in $result."
  jq -n --arg id "$snapshot_id" --arg repository "$repository_id" --arg host "$host" \
    --arg source "$source_home" \
    '{snapshot_id: $id, repository_id: $repository, host: $host, source_path: $source}' \
    >"$result/receipt.tmp"
  mv -- "$result/receipt.tmp" "$result/backup-receipt.json"
  printf '%s\n' "$result"
  exit 0
fi

[[ "$input" == /* && -f "$input" && ! -L "$input" && -O "$input" &&
  "$(stat "${mode_args[@]}" "$input")" == 600 ]] ||
  fail "Use a private backup receipt with mode 600, owned by the recovery account."
if ! receipt=$(jq -ser --arg host "$host" --arg source "$source_home" '
  select(length == 1) | .[0] | objects |
  select(.host == $host and .source_path == $source and
    (.snapshot_id | strings | test("^[a-f0-9]{64}$")) and
    (.repository_id | strings | test("^[a-f0-9]{64}$"))) |
  [.snapshot_id, .repository_id] | @tsv' "$input" 2>/dev/null); then
  fail "Use the successful backup receipt for the requested host and source path."
fi
IFS=$'\t' read -r snapshot_id expected_repository_id <<<"$receipt"
result=$(mktemp -d "$private_parent/recovery.XXXXXXXX")

if ! repository_id=$(read_repository_id 2>"$result/repository.stderr"); then
  fail "Could not read the repository ID. Review the private logs in $result."
fi
[[ "$repository_id" == "$expected_repository_id" ]] ||
  fail "Repository ID does not match the backup receipt. Review $result."

# The snapshot records the physical source even when the tree uses relative paths.
if ! restic "${restic_args[@]}" --json snapshots -- "$snapshot_id" \
  >"$result/snapshot.json" 2>"$result/snapshot.stderr" ||
  ! jq -e --arg id "$snapshot_id" --arg host "$host" --arg tag "$tag" --arg path "$source_home" \
    'length == 1 and (.[0] |
      .id == $id and .hostname == $host and .paths == [$path] and
      ((.tags // []) | index($tag) != null))' "$result/snapshot.json" >/dev/null; then
  fail "Snapshot ID, host, source path, or tag could not be verified. Review $result."
fi

if ! restic "${restic_args[@]}" check >"$result/check.log" 2>&1; then
  fail "Repository check failed. Review the private logs in $result."
fi
mkdir -m 700 "$result/restore"
if ! restic "${restic_args[@]}" restore --overwrite never --verify --include "/$relative_home" \
  --target "$result/restore" -- "$snapshot_id" >"$result/restore.log" 2>&1; then
  fail "Restore failed. Review the private logs in $result."
fi
[[ -d "$result/restore/$relative_home" && ! -L "$result/restore/$relative_home" ]] ||
  fail "Restored home is missing from the expected tree. Review $result."
printf '%s\n' "$result"

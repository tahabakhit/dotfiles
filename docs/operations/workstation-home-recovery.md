# Back up and restore a workstation home

Use this procedure for the first manual restic backup and scratch restore
on macOS with APFS or Linux with Btrfs. A local rehearsal does not prove
off-host recovery.

## Confirm the repository and recovery access

1. Confirm the backup destination and account with the owner. Obtain separate
   approval for repository provisioning, the first backup, and the restore
   and recovery host. Prepare the approved repository before running a backup.
2. Verify that you can recover the credential and reach the same repository
   from a second device without relying on the source workstation or its
   unlocked password manager. Keep the exact target, repository ID, and
   credential recovery instructions in independently accessible protected
   storage. Check capacity on the NAS and reserve time and bandwidth for
   the first upload and full restore.
3. Use Bash, jq, and restic 0.20.0. Set `RESTIC_REPOSITORY_FILE` to the absolute
   path of a private file containing the approved locator. For the NAS SSH
   transport, set `DARI_HOME_RESTIC_RCLONE_PROGRAM` to the reviewed SSH and
   rclone command from the protected transport record. Require strict host
   checking with the independently verified pin, batch authentication, and
   no agent forwarding. From the recovery device, verify that its SSH
   identity can authenticate with the pinned NAS key without access to the
   source device's SSH agent. Verify the restic password provider separately.
4. Set `RESTIC_PASSWORD_COMMAND` to the approved provider command, such as
   `secret <item-name>` for an authorized keychain item. The provider must
   work under the actual backup or recovery account. Avoid shell tracing and
   keep provider output inside restic.

   ```sh
   export RESTIC_REPOSITORY_FILE DARI_HOME_RESTIC_RCLONE_PROGRAM RESTIC_PASSWORD_COMMAND
   unset RESTIC_REPOSITORY RESTIC_PASSWORD RESTIC_PASSWORD_FILE
   ```
5. Read the opened repository ID and compare it to the protected record.
   Set and export `DARI_HOME_RESTIC_REPOSITORY_ID` to the approved full ID
   from that record before running a backup. The helper opens the same
   locator for the ID check and backup. Repeat the repository ID check on
   the recovery host before restoring. Run the commands from the Dotfiles
   checkout. Enter the approved values in your shell before copying the
   commands.

   ```sh
   restic --repository-file "$RESTIC_REPOSITORY_FILE" \
     -o "rclone.program=$DARI_HOME_RESTIC_RCLONE_PROGRAM" cat config |
     jq -er '.id'
   : "${DARI_HOME_RESTIC_REPOSITORY_ID:?Set the approved repository ID from the recovery record}"
   export DARI_HOME_RESTIC_REPOSITORY_ID
   ```

Keep any repository output and run logs in a private location. Coordinate
with the repository owner if you encounter a lock.

## Prepare a consistent source

On either host, verify the home path and inventory mounts and subvolumes
beneath it. Include agent state, dirty and ignored worktree files, and any
repositories or Git metadata required for recovery. Record symlinks that
point outside the home and arrange separate coverage for required targets.
Quiesce application writers or use an application-supported export when an
atomic filesystem snapshot does not give the required database consistency.

Choose each exclusion with the owner. Give restic an absolute exclusion file
path, even if the file is empty. Anchor paths inside the source snapshot,
including its temporary mount or staging prefix. Restic matches the absolute
source paths even when the backup command uses a relative home path.
The backup stays on the home filesystem. Review every skipped mount and
subvolume for data that needs separate coverage.
[Restic backup paths and exclusions](https://restic.readthedocs.io/en/stable/040_backup.html)

### Mac mini

1. Confirm the APFS Data volume with `diskutil info /System/Volumes/Data`.
   Review `man tmutil` and `man mount_apfs` on the Mac. With owner approval,
   run `sudo tmutil localsnapshot`. Compare the output of
   `diskutil apfs listSnapshots /System/Volumes/Data` before and after. Record
   the name and UUID of the newly created Data snapshot.
2. Set `source_root` to a fresh, empty, private mount directory outside the home
   and sync roots. Use its physical path, such as one under `/private/var/tmp`.
   Set `apfs_snapshot` to the exact name you recorded. Mount the snapshot.

   ```sh
   sudo /sbin/mount_apfs -o rdonly,nobrowse -s "$apfs_snapshot" \
     /System/Volumes/Data "$source_root"
   ```

3. Check `mount` and `diskutil info "$source_root"`. Verify the selected
   snapshot, read-only access, and active ownership. Set `backup_host` to
   `mac-mini-m4` and `relative_home` to `Users/<owner>`. Confirm that
   `"$source_root/$relative_home"` is the expected home and that the backup
   account can read it.
4. Review cloud-synced and system-managed paths, including root-owned files.
   Decide how to preserve required files and ACLs the backup account cannot
   read. Recheck readability on the chosen APFS snapshot.

### Linux with Btrfs

1. Run `findmnt --target "$HOME" --output TARGET,FSTYPE,FSROOT,OPTIONS`
   to verify the Btrfs source for the home filesystem. The commands below
   assume `/home` is the home subvolume; adapt them if the mount differs.
2. Inspect Btrfs subvolumes and all nested mounts under the home. A snapshot
   omits nested subvolume contents. Arrange separate coverage for required
   data outside the chosen snapshot.
   [Btrfs snapshot behavior](https://btrfs.readthedocs.io/en/stable/btrfs-subvolume.html)
3. Set `source_root` to a fresh private directory outside `/home` and sync
   roots, on the same Btrfs filesystem. Compare
   `findmnt -n -o UUID --target /home` and
   `findmnt -n -o UUID --target "$source_root"`. Require the same nonempty
   UUID and a destination that you can write. With owner approval, create
   the read-only snapshot under the staging root.

   ```sh
   sudo btrfs subvolume snapshot -r /home "$source_root/home"
   btrfs property get -t subvol "$source_root/home" ro
   ```

4. Require `ro=true`. Set `backup_host` to `pc-cachyos` and `relative_home`
   to `home/<owner>`. Verify the source tree and readability as the intended
   backup account. For remote operation, verify the target host key and
   noninteractive login with the intended SSH identity first.

The helper uses `mac-mini-m4` and `pc-cachyos` as backup labels for the
APFS and Btrfs workflows, not as connection addresses.

## Run one manual backup

1. Capture a private sample baseline from the prepared source. Include
   current agent state, a dirty worktree file, a file adjacent to an
   exclusion, a symbolic link, and representative permission or metadata
   cases. Record SHA-256 hashes, literal link targets, numeric UID and GID,
   mode, and required extended attributes and ACLs. Keep the baseline with
   the protected recovery record so that an independent recovery operator
   can compare it.
2. Set `excludes` to the reviewed exclusion file and `result_parent` to a
   physically resolved directory with mode `700` outside the home and sync
   roots. Run as the intended backup account, with the approved restic
   environment.

   ```sh
   bash scripts/home-recovery.sh backup "$backup_host" "$source_root" \
     "$relative_home" "$excludes" "$result_parent"
   ```

3. Require exit `0` and `backup-receipt.json` in the new result directory.
   Review `backup.stderr` and the file count and source bytes in
   `backup.jsonl`. Investigate read failures, skipped required data, and
   unexpected warnings. Restic can write an incomplete snapshot and exit
   `3`. The helper generates a receipt after exit `0` with the full snapshot
   ID, repository ID, host, and physical source path. Transfer the original
   receipt intact through protected storage to the independent recovery
   operator. Record `source_root` and `relative_home` with it to reuse the
   same inputs.
   [Restic exit status](https://restic.readthedocs.io/en/stable/075_scripting.html)

Keep the source snapshot until you record the baseline and settle any
readability questions. Unmount the Mac scratch mount when finished.
Remove a task-owned APFS or Btrfs snapshot only with owner approval and
after verifying its exact identity.

## Restore the fixed snapshot and compare

1. On the recovery host, use the recovered credential and compare the
   repository ID against the protected record. Choose a directory with mode
   `700` outside the live home, sync roots, and the backup source. Check
   its physical path, mount identity, access controls, and free space.
   Allow space for the full home and reserve headroom for metadata and
   the repository cache.
2. Set `scratch_parent` to that physical directory. Set `backup_receipt` to
   the absolute path to the original, unedited receipt from the accepted
   backup. Keep it in protected storage with mode `600` and owned by the
   recovery account. Set `source_root` to the physical path recorded on the
   backup host. The restore uses that path to verify snapshot metadata.

   ```sh
   bash scripts/home-recovery.sh restore "$backup_host" "$source_root" \
     "$relative_home" "$backup_receipt" "$scratch_parent"
   ```

3. Require exit `0`. Review `check.log` and `restore.log` in the new result
   directory. The script verifies the repository ID against the receipt,
   then checks the snapshot ID, host, tag, and source path. It runs a
   structural `restic check` and restores the home with
   `--overwrite never --verify` under `restore/$relative_home`.
   Review any warnings. The verified restore reads the selected home's data.
   A separately approved `restic check --read-data` reads all repository
   packs. [Restic repository checks](https://restic.readthedocs.io/en/stable/045_working_with_repos.html)
4. Compare the recovered samples against the baseline. Use
   `shasum -a 256` on macOS or `sha256sum` on Linux for file bytes and
   `readlink` for raw link targets. On macOS, use `stat -f '%u %g %Lp'`,
   `xattr -px <attribute>`, and `ls -lde`. On Linux, use
   `stat -c '%u %g %a'`, `getfattr --only-values -n <attribute>`, and
   `getfacl -cn`. Use compatible filesystems and equivalent numeric
   identities for the ownership comparison. Record any metadata requiring
   another preservation or restore method, including required Mac ACLs
   and ownership that the recovery account cannot set.
5. Check the agreed application exports or databases in disposable paths.
   Record the host, scope, successful checks, and unresolved gaps. Keep
   snapshot IDs, private file paths, logs, and recovered files out of Git.
   Verify off-LAN access and console fallback. Obtain separate approval
   before enabling schedules.

## Rehearse locally

Run the disposable restic fixture from the Dotfiles checkout.

```sh
bash scripts/test-home-recovery.sh
```

The fixture checks the backup receipt and scratch restore with synthetic
files. It does not connect to a workstation or off-host repository.

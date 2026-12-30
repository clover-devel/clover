# Migrate from Clover to Wolf-Fi OS

[Português](../migrar-do-clover.md) | **English**

Clover is the previous base of Wolf-Fi OS. If you are on Clover, you can
switch to Wolf-Fi without reinstalling the system: the
`wolf-fi-migrate-from-clover` script removes the Clover packages,
repositories and look files, installs the Wolf-Fi repository and packages,
applies the Wolf-Fi identity and the Pop look, and checks the result.

Nothing in `/home` is deleted. A backup of `/etc` and the package list is made
before any change, and you can go back with `--rollback`.

## Before you start

- You need internet and an account with `sudo` (administrator).
- Back up your important files. The migration changes the system; your
  personal data stays, but a copy is always good to have.
- Close open programs. The migration stops Clover services and swaps
  packages; reboot at the end.

```bash
which wolf-fi-migrate-from-clover
# /usr/local/bin/wolf-fi-migrate-from-clover
```

If the command does not exist, install the package that ships the script:

```bash
sudo apt install --reinstall wolf-fi-magic
```

## 1. See the current state

```bash
wolf-fi-migrate-from-clover --check
```

This changes nothing. It shows whether Clover was detected, how many Clover
packages are installed and whether the Wolf-Fi repository already exists.

## 2. See what will happen

```bash
wolf-fi-migrate-from-clover --dry-run
```

The `--dry-run` shows the commands (such as `apt-get purge` and
`apt-get install`) without running any of them.

## 3. Migrate

```bash
sudo wolf-fi-migrate-from-clover
```

The script does this, in order:

1. Saves `/etc` and the package list to `/var/backups/wolf-fi/`:
   - `wolf-fi-clover-etc-<date>.tar.gz` (the `/etc` backup)
   - `wolf-fi-clover-etc-<date>.packages` (what was removed and what was
     installed)
2. Stops the Clover services and removes their boot scripts.
3. Removes the Clover packages (`clover-*`) and the old login manager.
4. Removes the old Clover repository entries and installs the signed Wolf-Fi
   repository.
5. Installs Wolf-Fi and the packages of your edition (Desktop, Summit, Server
   or Netinstall).
6. Applies the Wolf-Fi identity (os-release, GRUB, SDDM, Plasma) and the
   Wolf-Fi Pop look.
7. Moves the old Clover settings to
   `~/.local/share/wolf-fi/migrated-from-clover`.
8. Checks the result and prints the verification list.

At the end you see:

```
Migration done. Reboot to start Wolf-Fi OS.
```

Reboot:

```bash
sudo reboot
```

## 4. Check after the reboot

```bash
wolf-fi-migrate-from-clover --verify
```

You can also run the general health check:

```bash
wolf-fi-doctor
```

## If something goes wrong: go back

The script keeps the backup. To restore:

```bash
sudo wolf-fi-migrate-from-clover --rollback
```

Without an argument it uses the newest backup in `/var/backups/wolf-fi/`.
To pick a file:

```bash
sudo wolf-fi-migrate-from-clover --rollback /var/backups/wolf-fi/wolf-fi-clover-etc-<date>.tar.gz
```

`--rollback` restores `/etc` and reinstalls Clover. Reboot after it.

List the backups:

```bash
ls -lh /var/backups/wolf-fi/
```

## Command summary

| What | Command |
|---|---|
| Show the state (changes nothing) | `wolf-fi-migrate-from-clover --check` |
| Show the commands (changes nothing) | `wolf-fi-migrate-from-clover --dry-run` |
| Migrate for real | `sudo wolf-fi-migrate-from-clover` |
| Check the result | `wolf-fi-migrate-from-clover --verify` |
| Go back to Clover | `sudo wolf-fi-migrate-from-clover --rollback` |
| Help | `wolf-fi-migrate-from-clover --help` |

## Common questions

**Do I need to reinstall the system?**
No. The script swaps packages and the repository on the current system.

**Are my files deleted?**
No. `/home` stays as it is. The old Clover settings move to
`~/.local/share/wolf-fi/migrated-from-clover`.

**Can I use `sudo wolf-fi-migrate`?**
Yes. If `wolf-fi-migrate` finds Clover, it calls
`wolf-fi-migrate-from-clover` by itself.

**Does the script block anything?**
`wolf-fi-apt-guard` stays active. The script only allows the removal of
`clover-*` packages, and only during the migration; the protected Wolf-Fi
packages stay blocked.

**What if the migration stops halfway?**
Run `sudo wolf-fi-migrate-from-clover --rollback` and try again. The newest
backup is in `/var/backups/wolf-fi/`.

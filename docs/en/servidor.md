# Wolf-Fi Server

[Português](../servidor.md) | **English**

**Wolf-Fi Server** is the edition for servers, homelabs and corporate environments. The base is **stable Devuan Excalibur** (Debian 13 without `systemd`), with SysVinit, LTS kernel and **no graphical environment**.

ISO: `wolf-fi-server-amd64.iso` (hybrid BIOS + UEFI, live and installer).

## Included out of the box

- SSH (`openssh-server`), `ufw`, `fail2ban`, `cron`, `rsyslog`, `unattended-upgrades`, `borgbackup`.
- Text-mode networking through `network-manager` (`nmcli`/`nmtui`), with `nftables`/`ufw`.
- Tools: `tmux`, `screen`, `htop`, `ncdu`, `sysstat`, `lm-sensors`, `smartmontools`, `rsync`, `jq`, `git`, `gnupg`, `nfs-common`, `cifs-utils`, `sshfs`, `testdisk`, `gddrescue`.
- Firmware and CPU microcode, LTS kernel, `zram` and `wolf-fi-bootcheck` (SysVinit).
- Signed Wolf-Fi APT repository with key and pin 600.

## Installation

On the live system, login is `wolf-fi` and password is `wolf-fi` (also shown in `/etc/issue` on the console). Run:

```bash
sudo wolf-fi-server-install     # opens Calamares in minimal X11 (openbox), no desktop
```

Calamares partitions the disk (BIOS/UEFI), installs the system, configures user, keyboard, network and GRUB. At the end, the installer and the minimal X11 used by it are removed from the installed system. The system boots to a text console with SSH enabled.

## Commands (`wolf-fi-server`)

Every command shows the exact command before running. Use `--dry-run` to only see the commands.

```text
wolf-fi-server status                        overview (host, kernel, init, memory, SSH, firewall)
wolf-fi-server doctor                        read-only health check
wolf-fi-server service list                  /etc/init.d services and boot state
wolf-fi-server service start|stop|restart|enable|disable NAME
wolf-fi-server ssh status|enable|disable     SSH at boot
wolf-fi-server ssh port 2222                 change port (drop-in in /etc/ssh/sshd_config.d)
wolf-fi-server ssh root-login off            block direct root login
wolf-fi-server firewall status|enable|disable
wolf-fi-server firewall allow|deny|delete SPEC
wolf-fi-server user list|add NAME [--sudo]|del NAME|passwd NAME
wolf-fi-server share list|add PATH NAME|remove NAME   (Samba)
wolf-fi-server homelab list|install APP|remove APP
wolf-fi-server enterprise check|harden
wolf-fi-server install                       open the installer (live mode)
```

### Homelab

`wolf-fi-server homelab list` shows ready apps: `files` (Samba), `web` (nginx), `dns` (BIND), `dhcp` (ISC DHCP), `vpn` (WireGuard), `backup` (Borg), `media` (Transmission), `monitor` (Glances) and `print` (CUPS). `install` installs from APT, enables with `update-rc.d` and prints the next step.

### Enterprise

- `wolf-fi-server enterprise check` lists what is missing for a more secure server.
- `wolf-fi-server enterprise harden` applies:
  - SSH without root login, `MaxAuthTries 4`, no X11 forwarding;
  - network and kernel `sysctl` hardening (rp_filter, syncookies, redirects, dmesg_restrict);
  - `unattended-upgrades` enabled (through cron, without systemd);
  - `ufw` denying incoming traffic by default with SSH allowed.

Test a new SSH login before closing the current session.

## Why it is not just Debian Server

- No `systemd`: SysVinit, `update-rc.d` and `/etc/init.d` everywhere.
- Wolf-Fi theme, GRUB, MOTD, repository and identity ready.
- Sysadmin, homelab and enterprise helpers in one command, all with `--dry-run`.
- LTS kernel and conservative updates (no backports by default).
- `wolf-fi-doctor` and an installer with Wolf-Fi branding.

## Build

```bash
make build-server
bash scripts/verify-repo.sh --iso dist/wolf-fi-server-amd64.iso
```

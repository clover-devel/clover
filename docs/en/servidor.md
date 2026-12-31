# Server administration tools

[Português](../servidor.md) | **English**

There is no dedicated Clover Server edition or ISO. The optional `clover-server` package remains available for managing services, SSH, firewall, users and homelabs on Devuan/Clover installations.

## Included out of the box

- SSH (`openssh-server`), `ufw`, `fail2ban`, `cron`, `rsyslog`, `unattended-upgrades`, `borgbackup`.
- Text-mode networking through `network-manager` (`nmcli`/`nmtui`), with `nftables`/`ufw`.
- Tools: `tmux`, `screen`, `htop`, `ncdu`, `sysstat`, `lm-sensors`, `smartmontools`, `rsync`, `jq`, `git`, `gnupg`, `nfs-common`, `cifs-utils`, `sshfs`, `testdisk`, `gddrescue`.
- Firmware and CPU microcode, LTS kernel, `zram` and `clover-bootcheck` (SysVinit).
- Signed Clover APT repository with key and pin 600.

Install `clover-server` from the Clover APT repository. Commands support `--dry-run` so you can inspect actions before applying them.

## Commands (`clover-server`)

Every command shows the exact command before running. Use `--dry-run` to only see the commands.

```text
clover-server status                        overview (host, kernel, init, memory, SSH, firewall)
clover-server doctor                        read-only health check
clover-server service list                  /etc/init.d services and boot state
clover-server service start|stop|restart|enable|disable NAME
clover-server ssh status|enable|disable     SSH at boot
clover-server ssh port 2222                 change port (drop-in in /etc/ssh/sshd_config.d)
clover-server ssh root-login off            block direct root login
clover-server firewall status|enable|disable
clover-server firewall allow|deny|delete SPEC
clover-server user list|add NAME [--sudo]|del NAME|passwd NAME
clover-server share list|add PATH NAME|remove NAME   (Samba)
clover-server homelab list|install APP|remove APP
clover-server enterprise check|harden
```

### Homelab

`clover-server homelab list` shows ready apps: `files` (Samba), `web` (nginx), `dns` (BIND), `dhcp` (ISC DHCP), `vpn` (WireGuard), `backup` (Borg), `media` (Transmission), `monitor` (Glances) and `print` (CUPS). `install` installs from APT, enables with `update-rc.d` and prints the next step.

### Enterprise

- `clover-server enterprise check` lists what is missing for a more secure server.
- `clover-server enterprise harden` applies:
  - SSH without root login, `MaxAuthTries 4`, no X11 forwarding;
  - network and kernel `sysctl` hardening (rp_filter, syncookies, redirects, dmesg_restrict);
  - `unattended-upgrades` enabled (through cron, without systemd);
  - `ufw` denying incoming traffic by default with SSH allowed.

Test a new SSH login before closing the current session.

The `infra` profile in `clover-profile` also installs network tools; these helpers are not a separate edition or image.

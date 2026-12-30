# Troubleshooting

[Português](../solucao-de-problemas.md) | **English**

## ISO build

| Symptom | Likely cause | Fix |
|---|---|---|
| Failed to download debootstrap or keyring | Devuan mirror down or blocked | Retry with `DEVUAN_MIRROR=http://deb.devuan.org/merged` |
| `debootstrap` complains about the key | Missing `gpgv` on the host | Install `gpgv` |
| `dpkg -i` of local packages fails | File conflict with a package from the list | Read step 02 log. The file must use `dpkg-divert` or leave the package list |
| Aborts with "systemd was installed" | Some package pulled systemd | Remove that package from `config/packages.list` |
| `grub-mkrescue: unknown mode '-rock'` | `-rock` was passed to xorriso | Fixed in `03-build-iso.sh` (`grub-mkrescue` already uses Rock Ridge) |
| ISO does not boot on UEFI | Missing `grub-efi-amd64-bin` or `mtools` on host | Install the packages and retry |
| GRUB shows `error: ... sparse file not allowed` on btrfs | `GRUB_DEFAULT=saved` with `GRUB_SAVEDEFAULT=true` writes `grubenv`, which GRUB cannot do on btrfs, ZFS or LVM | Fixed in `wolf-fi-base-config`: `GRUB_DEFAULT=0` and `GRUB_SAVEDEFAULT=false` in `/etc/default/grub.d/99-wolf-fi-branding.cfg`. Update the package or edit the file and run `sudo update-grub`. If the warning remains, check `grep -rn 'save_env\|load_env' /etc/grub.d/`, comment `save_env` lines in custom scripts and run `sudo update-grub` again |
| ISO larger than 2050 MB | Docs or locales not cleaned, or a new large package | Check step 03 log and run `make clean` |
| "target is busy" on umount | A process is using a file in the chroot | The trap uses `umount -l`. Run `make clean` and retry |
| Build stuck with a held mount | A previous run was interrupted | `make clean` unmounts `/proc`, `/sys`, `/dev`, `/dev/pts` and `/run`, and cleans `/tmp/wolf-fi-build` |

## Live system

| Symptom | Likely cause | Fix |
|---|---|---|
| No network in live mode | `network-manager` stopped | `sudo /etc/init.d/network-manager start` |
| Login screen does not appear | `sddm` service stopped | `sudo /etc/init.d/sddm start` and check `tail -f /var/log/syslog` |
| Autologin does not enter Plasma | Wayland session instead of X11 | Adjust `Session=` in `/etc/sddm.conf.d/10-wolf-fi.conf` |
| Desktop does not open Sucuri | `.desktop` without execute permission | `chmod +x ~/Desktop/central-wolf-fi.desktop` |
| zram is not active | Service stopped or kernel without zram | `sudo /etc/init.d/zramswap start` and `wolf-fi-doctor --text` |
| Store (KDE Discover) shows no packages or fails to install | PackageKit cache or outdated APT lists | `sudo pkill packagekitd` and reopen the store; run `sudo apt update` |
| Store shows "Could not load applications" on home screen | Missing AppStream catalog | Run `sudo wolf-fi-store-catalog` or the Sucuri action "Update store catalog" |

## Disk installation

| Symptom | Likely cause | Fix |
|---|---|---|
| Installer fails to create partitions | Disk busy or mounted | Close programs using the disk and retry; check `dmesg` |
| System does not boot after install | Wrong GRUB target or UEFI mode | Boot the live ISO and run `wolf-fi-install` again or repair GRUB with `chroot` |
| Wrong edition identity after install | Release package missing | Run `sudo wolf-fi-migrate` or install the correct `wolf-fi-*-release` package |
| SDDM or LightDM does not start | Service disabled or wrong display manager | Enable the service with `update-rc.d` and check `wolf-fi-services` |
| Login screen does not show the desktop background | SDDM wallpaper not synced | `sudo wolf-fi-wallpaper-sync` |

## APT repository and CI

| Symptom | Likely cause | Fix |
|---|---|---|
| `apt update` fails with signature error | Old key or wrong `wolf-fi.list` | Run `sudo bash scripts/fix-old-repo-url.sh` or `sudo wolf-fi-migrate`, then `sudo apt update` |
| `apt update` fails with "not valid yet" | Client clock a few minutes behind | Sync the clock (`date -s` or NTP) and retry; the repository backdates `Release` by 2 hours |
| Packages not found after adding repository | Component or suite wrong | Use `excalibur main` for Summit LTS; Desktop/Lite alfa uses `excalibur main alfa` through `wolf-fi-upgrade-27.01` |
| GitHub Actions publish fails | Missing `WOLF_FI_GPG_PRIVATE_KEY` secret | Configure the signing key secret; see [ci-cd.md](ci-cd.md) |
| ISO workflow fails | Build dependency missing or mirror down | Check the failed step log; retry workflow |

## Useful checks

```bash
wolf-fi-doctor --text
wolf-fi-migrate --check
wolf-fi-services
wolf-fi-server status
ps -p 1 -o comm=
/etc/init.d/zramswap status
free -h
tail -f /var/log/wolf-fi/central-wolf-fi.log
```

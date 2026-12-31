# ISO build and tests

[Português](../build.md) | **English**

## Requirements

- Debian, Ubuntu or derivative on `amd64`, with root access.
- Host packages:

```bash
sudo apt-get install -y ca-certificates curl wget xz-utils gpgv dpkg-dev \
    xorriso squashfs-tools zstd mtools dosfstools \
    grub-pc-bin grub-efi-amd64-bin grub-common fdisk parted
# Optional QEMU smoke test: qemu-system-x86
```

- About 10 GB free in `/tmp` and internet access to `deb.devuan.org`.

Step 01 downloads and extracts `debootstrap` and `devuan-keyring` into `/tmp/clover-build/`. The Devuan key is copied temporarily to `/usr/share/keyrings` and removed at the end of the step.

## Commands

```bash
sudo make build                # verify + Desktop ISO (clover-amd64.iso) + check-size
sudo make build-summit         # verify + Clover Summit ISO
sudo make build-all            # Desktop and Summit in sequence
sudo bash scripts/build.sh     # same as make build (desktop edition)
sudo CLOVER_EDITION=summit bash scripts/build.sh
make verify                    # verify-repo.sh (lint, .deb, policies, dry-run, ISO if present)
make check-size ISO_NAME=clover-summit-amd64.iso MAX_ISO_MB=2050
make smoke-iso ISO_NAME=clover-summit-amd64.iso
make clean                     # unmount chroots and remove temporary files
```

Only two ISO editions are maintained: `desktop` and `summit`, configured in `config/editions/desktop.env` and `config/editions/summit.env`. Both use KDE Plasma and SDDM on Devuan Excalibur. Desktop defaults to SysVinit and gets the current backports kernel plus LTS; Summit defaults to OpenRC with SysVinit as PID 1 and uses only the LTS kernel.

Runit remains an optional migration target through `clover-init`; it has no separate ISO or build target.

### Variables

| Variable | Default | Purpose |
|---|---|---|
| `CLOVER_WORK` | `/tmp/clover-build` | Work directory (chroot, logs, `pkgs/`) |
| `CLOVER_DIST` | `./dist` | Output directory |
| `CLOVER_MAX_ISO_MB` | `2050` | ISO size limit in decimal MB. The default ISO is around 1.0 to 1.1 GB; heavy extras stay in `clover-extras` |
| `CLOVER_SQUASH_COMP` | `zstd` | `zstd` or `xz` (with x86 BCJ) |
| `CLOVER_ZSTD_LEVEL` | `19` | zstd compression level |
| `CLOVER_SQUASH_BLOCK` | `1M` | SquashFS block size |
| `CLOVER_ISO_NAME` | per edition | `clover-amd64.iso` or `clover-summit-amd64.iso` |
| `CLOVER_EDITION` | `desktop` | `desktop` or `summit` |
| `DEVUAN_MIRROR` | `http://deb.devuan.org/merged` | Devuan mirror |
| `DEVUAN_SUITE` | `excalibur` | Devuan suite |

## Steps

### `scripts/01-debootstrap.sh`

1. Finds and downloads `debootstrap` and `devuan-keyring` from the Excalibur index and extracts them into `$CLOVER_WORK`.
2. Runs `debootstrap --variant=minbase --arch=amd64 --components=main excalibur` (the Devuan script already includes `devuan-keyring` and `sysvinit-core`).
3. Installs `config/sources.list`, `config/excalibur-backports.list` and `config/apt-preferences`.

### `scripts/02-chroot-setup.sh`

1. Mounts `/proc`, `/sys`, `/dev`, `/dev/pts` and `/run` with a trap that unmounts in reverse order, using `umount` and `umount -l`.
2. Installs packages from `config/packages.list` with `--no-install-recommends` (Plasma 6, Calamares, recovery, `fastfetch`, LTS kernel). LibreOffice Fresh, GIMP, Inkscape and development tools stay in `clover-extras`.
3. Installs the current backports kernel (`-t excalibur-backports`) and keeps the LTS kernel, checking at least 2 kernels in `/boot`.
4. Builds local `.deb` packages (`make-local-pkgs.sh`) and installs `clover-base-config`, `clover-magic` and `clover-calamares` with `dpkg -i`; checks `dpkg --audit` and `clover-*` packages.
5. Checks the selected edition init: SysVinit for Desktop, OpenRC for Summit; aborts if `systemd` appears or the selected init is incomplete.
6. Locales only `pt_BR.UTF-8` and `en_US.UTF-8`; keyboard `br`.
7. Enables desktop and network services through the selected SysVinit/OpenRC profile. Writes `/etc/clover-init.conf` with the edition default; `clover-init` also supports optional migration to runit.
8. Cleanup (APT, docs, man, extra locales, `machine-id`).

### `scripts/03-build-iso.sh`

1. Refuses to run with active mounts inside the chroot; cleans temporary files, logs and caches.
2. Removes installer-only packages, creates live user, sets autologin, installs GRUB BIOS+UEFI, generates SquashFS and ISO with `grub-mkrescue`.
3. Writes `SHA256SUMS`, `packages.manifest` and `backports.policy` into `dist/` and `/.disk/`.

### `scripts/build.sh`

Runs steps 01, 02 and 03 in order with logs in `$CLOVER_WORK/logs/`.

## Verification (`scripts/verify-repo.sh`)

`make verify` or `bash scripts/verify-repo.sh --no-iso` runs static lint, shell syntax, packaging, edition, identity, policy, tool behavior and site checks. With `--iso dist/<iso>` it also checks BIOS/UEFI files, kernel, initrd and SquashFS. With `--repo repo-out` it validates the generated APT repository (signature, indexes, versions, package list).

## QEMU boot smoke test (`scripts/smoke-iso.sh`)

```bash
make smoke-iso ISO_NAME=clover-summit-amd64.iso
```

Boots the ISO in QEMU with OVMF (BIOS and UEFI) and waits for `CLOVER_BOOT_OK`. Desktop and Summit each have a CI workflow; the Desktop workflow runs the QEMU boot checks.

## Manual verification

```bash
# on the live system:
clover-doctor --text
clover-services
ps -p 1 -o comm=
```

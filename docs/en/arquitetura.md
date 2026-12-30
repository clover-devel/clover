# Architecture and packages

[Português](../arquitetura.md) | **English**

## Repository layout

```text
.
├── .github/workflows/        # ISO builds, APT repository, verification and releases
├── org-profile/              # wolf-fi-os-maintainers organization profile source
├── site/                     # official website source (published to wolf-fi-os-maintainers/site)
├── config/
│   ├── editions/             # desktop, summit, server, trinity, summit-trinity, openbox, summit-openbox
│   ├── packages.list         # lean Desktop/Summit package list (no systemd, snap or PIM)
│   ├── packages-trinity.list # Lite Trinity / Summit Lite Trinity
│   ├── packages-openbox.list # Lite OpenBox / Summit Lite OpenBox
│   ├── packages-server.list  # Server (no desktop, SSH, firewall, Calamares)
│   ├── sources.list          # Devuan Excalibur + updates + security + non-free-firmware
│   ├── excalibur-backports.list
│   ├── apt-preferences       # backports pin 100
│   └── devuan-archive-keyring.gpg
├── packaging/                # local .deb sources (one directory per package)
├── repo/                     # public archive keyring and wolf-fi.list
├── scripts/                  # ISO build, package helpers, verification and repository tools
├── upstream/                 # upstream rebuild list and patches (+wolf-fiN)
├── docs/                     # Portuguese docs; docs/en/ has English translations
├── VERSION                   # WOLF_FI_VERSION, WOLF_FI_SERIES, WOLF_FI_NEXT_VERSION
└── Makefile                  # build, verify, repo, release checks
```

## Local `.deb` packages

- `wolf-fi-base-config`: Wolf-Fi identity (`os-release`, `lsb-release`, issue, motd), sysctl tuning, SysVinit zram service, SDDM live autologin, skeleton files, wallpapers, icons, store catalog and sysctl/security defaults.
- `wolf-fi-desktop-release`, `wolf-fi-summit-release`, `wolf-fi-server-release` (and Lite variants): edition identity packages; they conflict with each other and reapply identity on update.
- `wolf-fi-edition`: edition detection and helpers shared by editions.
- `wolf-fi-server`: server helpers and `wolf-fi-server` CLI (services, SSH, firewall, users, Samba, homelab, enterprise).
- `wolf-fi-magic`: Sucuri (`central-wolf-fi`), `wolf-fi-doctor`, `wolf-fi-services`, `wolf-fi-help`, `wolf-fi-welcome`, `wolf-fi-install`, `wolf-fi-update`, `wolf-fi-migrate`, `wolf-fi-look`, `wolf-fi-init`, `wolf-fi-rescue`, `wolf-fi-snapshot`, `wolf-fi-backup`, `wolf-fi-hardware`, `wolf-fi-power`, `wolf-fi-thermal`, `wolf-fi-liquorix`, `wolf-fi-conky`, `wolf-fi-themes` integration, `wolf-fi-wallpaper-sync`, `wolf-fi-typography-sync`, `wolf-fi-desktop-sync`, `wolf-fi-apparmor`, `wolf-fi-firewall`, `wolf-fi-profile`, `wolf-fi-dev`, `wolf-fi-enterprise`, `wolf-fi-upgrade-27.01` and helper wrappers.
- `wolf-fi-calamares`: Wolf-Fi branding, Calamares configuration, installer removal after install, post-install script and edition-aware cleanup.
- `wolf-fi-ui`: shared Python GTK 3 widgets, Wolf-Fi palette, icons and adaptive sizing for Wolf-Fi tools.
- `yogurt`: package manager unifying APT, Flatpak, Homebrew and AM (CLI and GTK 3 GUI).
- `wolf-fi-sound`: PipeWire equalizer and audio session helpers without systemd units.
- `wolf-fi-themes`: theme, panel layout and wallpaper center (layouts change only the panel; no automatic changes).
- `wolf-fi-conky`, `wolf-fi-snapshot`, `wolf-fi-liquorix`, `wolf-fi-power`, `wolf-fi-thermal`, `wolf-fi-apt-guard`, `wolf-fi-repo`, `wolf-fi-archive-keyring`: supporting tools and packages.
- Metapackages: `wolf-fi-desktop`, `wolf-fi-extras`, `wolf-fi-gaming`, `wolf-fi-devel`, `wolf-fi-design`, `wolf-fi-multimedia`, `wolf-fi-rescue`, `wolf-fi-vscode`, `wolf-fi-vscodium`, `wolf-fi-trinity`, `wolf-fi-openbox`.
- Release packages: Desktop/Summit/Lite variants and `wolf-fi-dotfiles`, `wolf-fi-edition`, `wolf-fi-base-config`.

## Why there is no `overlay/` copied on top

All Wolf-Fi changes are `.deb` packages tracked by dpkg. Files owned by base packages use `dpkg-divert` where necessary (`/etc/os-release`, Wayland sessions, default Plasma wallpaper). This keeps `apt`, `dpkg --audit` and updates consistent.

## Rules with the Debian/Devuan base

- Official Devuan Excalibur repositories, updates, security and `non-free-firmware`; Wolf-Fi repository signed with its own key.
- Backports at priority 100, only installed with explicit `-t excalibur-backports` or Sucuri actions.
- No `testing`/`sid`, no snap, no systemd, no unsigned source, no `curl | sh`.
- Existing package configuration and user preferences are respected; migrations only replace known old defaults and never overwrite user choices.

## Image cleanup

The ISO build removes APT lists, docs, man pages, extra locales, `/tmp`, `/var/tmp`, logs, `machine-id` and `resolv.conf`; message locales are only `pt_BR`, `pt`, `en`, `en_US` and `C`.

## Generated files

| File | Where | Content |
|---|---|---|
| `wolf-fi-amd64.iso` | `dist/` | Hybrid BIOS+UEFI ISO with SysVinit (optional runit through `wolf-fi-init`) |
| `SHA256SUMS` | `dist/` | ISO, `packages.manifest` and `backports.policy` |
| `packages.manifest` | `dist/` and `/.disk/packages.manifest` in the ISO | Installed packages, versions and architecture |
| `backports.policy` | `dist/` and `/.disk/backports.policy` in the ISO | Sources, pinning 100 and rules |
| APT repository | `gh-pages` branch of `wolf-fi-os-maintainers/wolf-fi` | `debian/dists/excalibur`, `debian/pool/main`, `debian/pool/alfa`, key, `wolf-fi.list`, `apt.html`, short `index.html` |
| Official site | separate `wolf-fi-os-maintainers/site` repository (Pages) | `https://wolf-fi-os-maintainers.github.io/site/` (`index.html` + `assets/`) |

## Visual identity

- Main brand: `wolf-fi-logo` icon (pixmaps and hicolor 256/512) and `distributor-logo.png`.
- Tux with wolf-fi: hicolor `wolf-fi-tux` icon (welcome). Calamares uses `wolf-fi-wordmark.png`.
- Signature: `wolf-fi-wordmark.png`.
- Default wallpaper: **Coast of Emerald**, in `/usr/share/backgrounds/wolf-fi/system76-fractal-mountains.png` and KDE package `/usr/share/wallpapers/Wolf-Fi-System76-Fractal-Mountains-by-Kate-Hazen-of-System76`. `wolf-fi-base-config` sets SDDM Breeze background, GRUB background, KDE splash and Plasma default wallpaper (`org.kde.breeze.desktop/contents/defaults` via `dpkg-divert`). `wolf-fi-desktop-sync` migrates the old default (Bamboo and Emerald Coast) to Coast of Emerald without touching custom choices; `wolf-fi-migrate` syncs SDDM after migration.
- Wolf-Fi wallpapers: 16 files in `/usr/share/backgrounds/wolf-fi/` and 16 packages in `/usr/share/wallpapers/Wolf-Fi*`, with credit in the filename and `metadata.json` (`Id` equal to the folder name, `Name`, `License`, `Authors`), and the image in `contents/images` as a symlink to `/usr/share/backgrounds/wolf-fi/`. They are 9 System76 wallpapers (Kate Hazen, Ian Hex of LightSweep; CC BY-SA 4.0) and 7 Unsplash/NASA public-domain photos (`Wolf-Fi-Unsplash-*`):
  - **System76:** Chainlink, Fractal Mountains (default for the KDE themes), Fractal Salad, Geometric adapted, Honeycomb, Old Man Smoked His Pipe, Robot, Unleash Your Robot and Unleash Your Robot Blue.
  - **Unsplash/NASA (`Wolf-Fi-Unsplash-*`):** Starry Desert Sky (Ahmadreza Sajadi, edited), Snowy Peaks (Benjamin Voros), Radio Telescope (Galen Crout), Grand Canyon Sunset (Jad Limcaco), Lunar Eclipse (Jake Hills), Moon Surface (NASA) and Nebula (NASA).
  WolfFiBreath themes use `defaultWallpaperTheme=Wolf-Fi-System76-Fractal-Mountains-by-Kate-Hazen-of-System76`. There is no extra wallpaper package.
- Protections: `wolf-fi-apt-guard` installs the APT hook (`/etc/apt/apt.conf.d/99wolf-fi-guard` + `/usr/lib/wolf-fi/apt-guard`), `/usr/local/bin/rm` wrapper, `wolf-fi-safety` and `/etc/profile.d/wolf-fi-safety.sh`. `wolf-fi-enterprise` (in `wolf-fi-magic`) provides panel, audit and office/server/homelab profiles over `wolf-fi-server`, `wolf-fi-profile` and APT, always with SysVinit.
- SVGs: `wolf-fi-logo.svg` and `distributor-logo.svg` embed `wolf-fi-logo.png`; `wolf-fi-tux.svg` embeds `wolf-fi-tux.png`. `*-symbolic.svg` files are dynamic (`currentColor`).

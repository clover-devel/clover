# Clover For Everyone

[Português](../clover-for-everyone.md) | **English**

Clover has an edition and a set of packages for each type of use. The idea is simple: instead of installing everything and deleting later, choose your profile and Clover installs the right set.

## Profiles

On Desktop and Summit (LTS), open **Sucuri > Clover For Everyone** or run `clover-profile`:

| Profile | For whom | What it installs |
|---|---|---|
| `student` | Student | LibreOffice, Zotero, Anki, typography fonts, PDF/OCR, Git, Python and programming tools |
| `developer` | Developer | `clover-devel`, rootless Podman, buildah, skopeo, compose and `docker`/`docker-compose` wrappers configured for SysVinit without systemd; use `clover-dev shell` in any project and `clover-dev setup docker` if you prefer Docker |
| `office` | Office | LibreOffice with Word-compatible fonts, HomeBank, KeePassXC, PDF Arranger, OCRmyPDF, Tesseract and Simple Scan |
| `musician` | Music producer | Ardour, Audacity, Hydrogen, QjackCtl, JACK, PipeWire JACK, LV2 plugins (LSP and Calf) and real-time permissions |
| `gamer` | Gamer | `clover-gaming`, Wine, Winetricks, GameMode, Mesa Vulkan/OpenGL, Vulkan tools, controller support, MangoHud defaults and native SysVinit tuning (`vm.max_map_count`, file descriptor limits and input/video/render groups) |
| `infra` | Infrastructure and networks | nmap, tcpdump, Wireshark, sshfs, net-tools, dnsutils, ethtool, tmux and Clover Server helpers |

```bash
clover-profile --list            # list profiles
clover-profile --dry-run gamer   # show the exact command without installing
sudo clover-profile apply gamer  # install the profile
```

The profile filters packages that do not exist in the current repository and warns. Nothing installs without showing the command first. After installing, log out and back in so new groups (`audio`, `input`, `video`, `render`, `docker`) apply. The `developer` profile sets up rootless Podman and `docker`/`docker-compose` wrappers; to switch to Docker run `sudo clover-dev setup docker` (it removes Podman so only one engine remains).

## Maintained editions

| Edition | ISO | For whom |
|---|---|---|
| **Clover GNU/Linux** (Desktop) | `clover-amd64.iso` | Daily use on KDE Plasma 6: office, study, games, multimedia and development |
| **Clover Summit** | `clover-summit-amd64.iso` | Work machines, schools and companies that want only the LTS kernel and conservative updates |

## What all editions share

- **Devuan Excalibur** base without `systemd`, KDE Plasma and SDDM. Desktop defaults to SysVinit; Summit defaults to OpenRC over SysVinit. Runit remains optional through `clover-init`.
- Signed Clover APT repository with pin 600, and opt-in backports (priority 100) only on Desktop.
- Calamares installer (BIOS and UEFI). After installation, Calamares and `clover-install` remove themselves from the installed system.
- Flat Remix Green Light is the default, with Dark/Darkest variants, Flat Remix Aurorae decorations and Breeze widgets; Clover Fluent remains available as an alternative.
- No telemetry and no snap. Flatpak and Flathub are ready to use, with no Flatpak apps preinstalled.

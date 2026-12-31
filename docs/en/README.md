# Wolf-Fi OS documentation

[Português](../README.md) | **English**

Wolf-Fi OS is a Linux distribution based on **Devuan Excalibur** (Debian 13 without systemd) with **SysVinit** (optional runit), KDE Plasma 6 on X11, Trinity Desktop, OpenBox and a Server edition. It keeps `apt`, the Devuan repositories and the Debian tools working as expected. Wolf-Fi adds a signed APT repository with its own packages, practical system tools and a small set of rebuilt upstream packages (`+wolf-fiN`).

Current release line: **26.12.40** (Summit LTS, branch `main`, APT component `main`). Desktop/Lite alfa: **27.01.11~alfa** (tag `27.01.9-alfa`, branch `alfa-27.01`, APT component `alfa`). Version scheme: `YY.MM.x`.

## Guides

- [Purpose and philosophy](proposito.md)
- [Features](features.md)
- [Wolf-Fi For Everyone (profiles and editions)](wolf-fi-for-everyone.md)
- [Wolf-Fi Summit LTS](lts.md)
- [Wolf-Fi Server](servidor.md)
- [Versions and release history](versoes.md)
- [27.01 roadmap and 26.12 LTS plan](roadmap-27.01.md)
- [Architecture and packages](arquitetura.md)
- [ISO build and tests](build.md)
- [APT repository and upstream rebuilds](repositorio-apt.md)
- [CI/CD (GitHub Actions)](ci-cd.md)
- [Troubleshooting](solucao-de-problemas.md)
- [Wolf-Fi Fluent flagship design](design-wolf-fi-fluent.md)
- [Team and credits](creditos.md)
- [Contributing guide](contributing.md)
- [Migrate from Clover to Wolf-Fi OS](migrar-do-clover.md)
- [Organization profile wolf-fi-os-maintainers](../../org-profile/profile/README.md)
- Official site (separate repository): https://wolf-fi-os-maintainers.github.io/site/

## Quick commands

```bash
central-wolf-fi                 # Sucuri (Python + GTK 3)
wolf-fi-look light|dark|fluent|fluent-dark|breeze|breeze-dark
wolf-fi-init status|list|set sysvinit|runit
wolf-fi-wallpaper-sync          # Plasma wallpaper to SDDM
wolf-fi-migrate --check         # current version and repository state
wolf-fi-doctor --text
scripts/check-release.sh       # release consistency check
wolf-fi-services
wolf-fi-rescue
wolf-fi-help
wolf-fi-conky list              # Conky/Clonky presets (wrapper: conky-manager2)
wolf-fi-snapshot --text         # Wolf-Fi Snapshot summary
wolf-fi-snapshot --dry-run      # custom live ISO plan
wolf-fi-liquorix status         # Liquorix repository/kernel state
wolf-fi-power status            # power profiles (power-profiles-daemon)
wolf-fi-power set power-saver   # balanced | power-saver | performance
wolf-fi-thermal status          # temperature, fans and Wi-Fi (MacBook/Broadcom)
sudo wolf-fi-thermal apply      # apply thermal tuning
wolf-fi-install
wolf-fi-update
yogurt search app              # Yogurt: APT + Flatpak + Homebrew + AM
yogurt install gh:owner/repo   # GitHub/GitLab release -> .deb -> APT
yogurt-gui                     # Yogurt GUI (GTK 3)
```

# Clover GNU/Linux documentation

[Português](../README.md) | **English**

Clover GNU/Linux is based on **Devuan Excalibur** (without systemd) and ships two KDE Plasma 6 editions: Desktop (SysVinit by default) and Summit (OpenRC service management with SysVinit as PID 1). Runit remains an optional migration target. Clover keeps `apt`, Devuan repositories and Debian tools working as expected, adding a signed APT repository, system tools and a small set of rebuilt upstream packages (`+cloverN`).

Current release line: **26.12.40** (Summit LTS, branch `main`, APT component `main`). Desktop alfa: **27.01.9~alfa** (tag `27.01.9-alfa`, branch `alfa-27.01`, APT component `alfa`). Version scheme: `YY.MM.x`.

## Guides

- [Purpose and philosophy](proposito.md)
- [Features](features.md)
- [Clover For Everyone (profiles and editions)](clover-for-everyone.md)
- [Clover Summit LTS](lts.md)
- [Server tools](servidor.md)
- [Versions and release history](versoes.md)
- [27.01 roadmap and 26.12 LTS plan](roadmap-27.01.md)
- [Architecture and packages](arquitetura.md)
- [ISO build and tests](build.md)
- [APT repository and upstream rebuilds](repositorio-apt.md)
- [CI/CD (GitHub Actions)](ci-cd.md)
- [Troubleshooting](solucao-de-problemas.md)
- [Clover Fluent flagship design](design-clover-fluent.md)
- [Team and credits](creditos.md)
- [Contributing guide](contributing.md)
- [The Clover Manifesto](manifesto-clover.md)
- [Code of Conduct](code-of-conduct.md)
- [Historical refactor notes](../archive/CHANGELOG_REFACTOR.md) · [Refactor summary](../archive/REFACTOR_SUMMARY.md)
- [Organization profile clover-devel](../../org-profile/profile/README.md)
- Official site (separate repository): https://clover-devel.github.io/site/

## Quick commands

```bash
central-clover                 # Sucuri (Python + GTK 3)
clover-look flat-remix-green-light|flat-remix-green-dark|flat-remix-green-darkest|fluent|fluent-dark|light|dark|breeze|breeze-dark
clover-init status|list|set sysvinit|openrc|runit
clover-wallpaper-sync          # Plasma wallpaper to SDDM
clover-migrate --check         # current version and repository state
clover-doctor --text
scripts/check-release.sh       # release consistency check
clover-services
clover-rescue
clover-help
clover-conky list              # Conky/Clonky presets (wrapper: conky-manager2)
clover-snapshot --text         # Clover Snapshot summary
clover-snapshot --dry-run      # custom live ISO plan
clover-liquorix status         # Liquorix repository/kernel state
clover-power status            # power profiles (power-profiles-daemon)
clover-power set power-saver   # balanced | power-saver | performance
clover-thermal status          # temperature, fans and Wi-Fi (MacBook/Broadcom)
sudo clover-thermal apply      # apply thermal tuning
clover-install
clover-update
yogurt search app              # Yogurt: APT + Flatpak + Homebrew + AM
yogurt install gh:owner/repo   # GitHub/GitLab release -> .deb -> APT
yogurt-gui                     # Yogurt GUI (GTK 3)
```

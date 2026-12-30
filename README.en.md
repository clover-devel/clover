# Clover GNU/Linux

[Português](README.md) | **English**

Clover is a Linux distribution for everyday use: simple, light, and free of `systemd`. It is based on stable Devuan (Debian without systemd), with KDE Plasma 6 on the desktop and SysVinit on every edition.

The goal is a system that works when you need it, without surprises. Serious where it matters, fun everywhere else, and always under your control.

## Editions

| Edition | For whom |
|---|---|
| **Desktop** · `clover-amd64.iso` | Everyday use with KDE Plasma 6, Clover Fluent theme and Coast of Emerald wallpaper |
| **Summit (LTS)** · `clover-summit-amd64.iso` | Work and study: LTS kernel and calm updates |
| **Lite Trinity / Lite OpenBox** | Light machines, with Trinity (TDM) or OpenBox (LightDM) and the Clover look |
| **Server** · `clover-server-amd64.iso` | Servers and homelabs, without a graphical interface |

Every ISO is offline: installs work without internet and without `netinstall`.

## What we value

- **Clarity:** every action shows the command before it runs and leaves a log in `/var/log/clover/`.
- **Control:** SysVinit by default; `runit` is optional and never required.
- **Continuity:** `apt` and the Devuan repositories work the way you already know.
- **Safety:** signed APT repository, checks with `clover-doctor`, and recovery tools.
- **Good humour:** a system can be reliable without feeling like a certification exam.

## Get started

- [Documentation in English](docs/en/README.md)
- [Documentação em português](docs/README.md)
- [Contributing guide](docs/en/contributing.md)
- [Download the ISOs](https://github.com/clover-devel/clover/releases)
- Site: https://clover-devel.github.io/site/
- APT repository: https://clover-devel.github.io/clover/debian

**Current version:** `26.12.40` (Summit LTS, `main` branch) · **Alpha:** `27.01.7~alfa` (`alfa-27.01` branch, tag `27.01.7-alfa`).

## Team

- **floatingskies** — founder and lead developer
- **Gugamineyt13** — co-founder and tester
- **Narayanls** — tester
- **Casual Knowledge Group** — outreach and community on [Fluxer](https://fluxer.gg/EFkj5lJ9)

See [Team and credits](docs/en/creditos.md).

Clover GNU/Linux — made with coffee, patience, and free software.

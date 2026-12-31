# Wolf-Fi OS

[Português](README.md) | **English**

Wolf-Fi is a Linux distribution for everyday use: simple, light, and free of `systemd`. It is based on stable Devuan (Debian without systemd), with KDE Plasma 6 on the desktop and SysVinit on every edition.

The goal is a system that works when you need it, without surprises. Serious where it matters, fun everywhere else, and always under your control.

## Editions

| Edition | For whom |
|---|---|
| **Desktop** · `wolf-fi-amd64.iso` | Everyday use with KDE Plasma 6 and the Wolf-Fi Pop look (Breeze base + Pop!_OS palette) |
| **Summit (LTS)** · `wolf-fi-summit-amd64.iso` | Work and study: LTS kernel and calm updates |
| **Netinstall** · `wolf-fi-netinstall-amd64.iso` | Minimal base with driver, edition and metapackage selection in Calamares |
| **Server** · `wolf-fi-server-amd64.iso` | Servers and homelabs, without a graphical interface |

The Desktop, Summit and Server ISOs are offline: they install without internet. Netinstall downloads what you choose.

## What we value

- **Clarity:** every action shows the command before it runs and leaves a log in `/var/log/wolf-fi/`.
- **Control:** SysVinit by default; `runit` is optional and never required.
- **Continuity:** `apt` and the Devuan repositories work the way you already know.
- **Safety:** signed APT repository, checks with `wolf-fi-doctor`, and recovery tools.
- **Good humour:** a system can be reliable without feeling like a certification exam.

## Coming from Clover

On Clover? See how to switch to Wolf-Fi without reinstalling the system:
[Migrate from Clover to Wolf-Fi OS](docs/en/migrar-do-clover.md).

The command is `sudo wolf-fi-migrate-from-clover`. It saves a backup in
`/var/backups/wolf-fi/`, removes the Clover packages and repositories,
installs Wolf-Fi, applies the Pop look and checks the result. To go back:
`sudo wolf-fi-migrate-from-clover --rollback`.

## Get started

- [Documentation in English](docs/en/README.md)
- [Documentação em português](docs/README.md)
- [Contributing guide](docs/en/contributing.md)
- [Download the ISOs](https://github.com/wolf-fi-os-maintainers/wolf-fi/releases)
- Site: https://wolf-fi-os-maintainers.github.io/site/
- APT repository: https://wolf-fi-os-maintainers.github.io/wolf-fi/debian

**Current version:** `26.12.40` (Summit LTS, `main` branch) · **Alpha:** `27.01.11~alfa` (`alfa-27.01` branch, tag `27.01.9-alfa`).

## Team

- **floatingskies** — founder and lead developer
- **Gugamineyt13** — co-founder and tester
- **Casual Knowledge Group** — outreach and community on [Fluxer](https://fluxer.gg/EFkj5lJ9)

See [Team and credits](docs/en/creditos.md).

Wolf-Fi OS — made with coffee, patience, and free software.

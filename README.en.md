# Clover GNU/Linux

[Português](README.md) | **English**

Clover is a Linux distribution for everyday use, based on Devuan Excalibur and free of `systemd` — designed as the distant-future software backbone for refurbished hardware that **Green Caps** will sell (if stock and timelines ever cooperate). Both official editions use KDE Plasma 6: Desktop with SysVinit and Summit with OpenRC services (SysVinit remains PID 1).

In practice, it is the result of a negotiation between two extremes: what **Float** (our Benevolent Dictator for Life) wanted in a `systemd`-free distro — explicit control, zero opaque abstraction, and very little patience for dark magic — and the sanity brake from **Gugamineyt13**, making sure it stays installable, predictable, and easy enough not to require a 1-million-page manual before the first boot. The goal remains simple: reuse hardware that still has life left in it, improve the base where it makes sense, and have enough structure to take a beating without pretending to be a NASA lab.

## Editions

| Edition | For whom |
|---|---|
| **Desktop** · `clover-amd64.iso` | Everyday use on rescued machines with KDE Plasma 6, Flat Remix Green, and Coast of Emerald wallpaper |
| **Summit (LTS)** · `clover-summit-amd64.iso` | Work, study, and longevity: Flat Remix Green, LTS kernel, and calm updates |

Every ISO is offline: installation works without internet.

## What we value

- **Clarity:** every action shows the command before it runs and leaves a log in `/var/log/clover/`, so when it breaks you know exactly what happened (and who to blame).
- **Frictionless control:** SysVinit on Desktop, OpenRC on Summit, and optional `runit` via Initmanager, `init` flexibility without turning daily use into a certification exam.
- **Continuity:** `apt` and the Devuan repositories work the way you already know, adding concrete tweaks and improvements on top of the base so we don't break this damn thing.
- **Reusability and structure:** built to squeeze more life out of limping hardware.
- **Humour:** you can have real resilience and a bit of humour, especially since I've been building this distro for 4 days without sleeping properly.

## Get started

- [Documentação em português](docs/README.md)
- [Documentation in English](docs/en/README.md)
- [Contributing guide](docs/en/contributing.md)
- [The Clover Manifesto](docs/en/manifesto-clover.md)
- [Code of Conduct](docs/en/code-of-conduct.md)
- [Download the ISOs](https://github.com/clover-devel/clover/releases)
- Site: https://clover-devel.github.io/site/
- APT repository: https://clover-devel.github.io/clover/debian

**Current version:** `26.12.40` (Summit LTS, `main` branch) · **Alpha:** `27.01.9~alfa` (`alfa-27.01` branch, tag `27.01.9-alfa`).

## Team

- **floatingskies (Float)**, BDFL, founder, and lead developer
- **Gugamineyt13**, co-founder, tester, and usability/stability supervision
- **Casual Knowledge Group**, outreach and community on [Fluxer](https://fluxer.gg/EFkj5lJ9)

See [Team and credits](docs/en/creditos.md).

Clover GNU/Linux, made for free software.

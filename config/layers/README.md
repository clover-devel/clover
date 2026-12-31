# Clover build layers

Each ISO edition is composed from declarative layers. A change in a shared
layer reaches every edition automatically.

| Layer | Contents | Used by |
|---|---|---|
| `00-base-core` | Devuan Excalibur, eudev, elogind, firmware, live, Calamares, Clover tools | all editions |
| `10-init-sysvinit` | SysVinit PID 1 and SysV runlevels | Desktop |
| `10-init-openrc` | OpenRC services with SysVinit PID 1 | Summit |
| `10-init-runit` | Optional runit PID 1 profile (not an ISO default) | available through `clover-init` |
| `10-kernel-standard` | current kernel from `excalibur-backports` (+ base LTS in GRUB) | Desktop |
| `10-kernel-lts` | LTS kernel from the Devuan Excalibur archive only | Summit |
| `20-de-plasma6` | KDE Plasma 6, SDDM, Clover Fluent/Breath | Desktop, Summit |

## Composition

`config/editions/<edition>.env` lists `CLOVER_LAYERS`. `scripts/edition.sh`
composes them into a temporary package list at build time, and
`scripts/compose-edition.sh` exposes the same composition for maintainers:

```bash
scripts/compose-edition.sh desktop              # print composed packages
scripts/compose-edition.sh --check-all          # verify packages*.list files
scripts/compose-edition.sh --sync-all           # rewrite packages*.list files
```

The legacy `config/packages*.list` files stay valid (fallback and CI contract)
and are generated from the layers. `make layers-check` runs `--check-all`.

## Supported editions

The maintained image matrix contains only Desktop KDE and Summit KDE. Desktop
defaults to SysVinit; Summit defaults to OpenRC with SysVinit as PID 1. Runit
remains an optional migration target, not a separate image. Every edition is
based on Devuan Excalibur. Use `make layers-check` after changing a layer or
edition package list.

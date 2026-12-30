# Clover build layers

Each ISO edition is composed from declarative layers. A change in a shared
layer reaches every edition automatically.

| Layer | Contents | Used by |
|---|---|---|
| `00-base-core` | Devuan Excalibur, SysVinit, eudev, elogind, firmware, live, Calamares, Clover tools | all editions |
| `10-kernel-standard` | current kernel from `excalibur-backports` (+ base LTS in GRUB) | Desktop, Lite Trinity, Lite OpenBox |
| `10-kernel-lts` | LTS kernel from the Devuan Excalibur archive only | Summit, Server, Netinstall, Summit Lite |
| `20-de-plasma6` | KDE Plasma 6, SDDM, Clover Fluent/Breath | Desktop, Summit |
| `20-de-trinity` | Trinity Desktop (TDE R14.1.x), TDM | Lite Trinity, Summit Lite Trinity |
| `20-de-openbox` | OpenBox, Polybar, Rofi, LightDM | Lite OpenBox, Summit Lite OpenBox |
| `20-headless-server` | Servermaster, minimal X11 for Calamares | Server |
| `25-netinstall` | Netinstall live KDE environment | Netinstall |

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

## Adding a new edition

1. Create `config/layers/20-de-<desktop>/packages.list` (and `layer.env`).
2. Create `config/editions/<edition>.env` with `CLOVER_EDITION`,
   `CLOVER_EDITION_NAME`, `CLOVER_ISO_NAME`, `CLOVER_KERNEL`,
   `CLOVER_DESKTOP_ENV`, `CLOVER_PACKAGES_LIST` (generated file) and
   `CLOVER_LAYERS="00-base-core 10-kernel-standard 20-de-<desktop>"`.
3. Add a sync mapping in `scripts/compose-edition.sh` (`EDITIONS`) and run
   `scripts/compose-edition.sh --sync <edition>`.
4. Add the ISO name and `max` size to the `Makefile` and a target
   `build-<edition>`, then run `make layers-check`.
5. Add the package list to `config/editions/` checks and a build workflow in
   `.github/workflows/`.

# Wolf-Fi OS build layers

Each ISO edition is composed from declarative layers. A change in a shared
layer reaches every edition automatically. Only **KDE Plasma 6** (Desktop,
Summit LTS, Netinstall) and **headless Server** exist — Trinity, OpenBox and
Lite were removed.

| Layer | Contents | Used by |
|---|---|---|
| `00-base-core` | Devuan Excalibur, SysVinit, eudev, elogind, non-free firmware, live, Calamares, Wolf-Fi tools | all editions |
| `10-kernel-standard` | current kernel from `excalibur-backports` (+ base LTS in GRUB) | Desktop |
| `10-kernel-lts` | LTS kernel from the Devuan Excalibur archive only | Summit LTS, Server, Netinstall |
| `20-de-plasma6` | KDE Plasma 6, SDDM, Wolf-Fi Pop Dark, Flatpak/Discover, power-profiles-daemon/wolf-fi-power, NVIDIA/AMD/Intel, dev toolchain | Desktop, Summit |
| `20-headless-server` | Servermaster, minimal X11 for Calamares | Server |
| `25-netinstall` | Netinstall live KDE environment | Netinstall |

## Composition

`config/editions/<edition>.env` lists `WOLF_FI_LAYERS`. `scripts/edition.sh`
composes them into a temporary package list at build time, and
`scripts/compose-edition.sh` exposes the same composition for maintainers:

```bash
scripts/compose-edition.sh desktop              # print composed packages
scripts/compose-edition.sh --check-all          # verify packages*.list files
scripts/compose-edition.sh --sync-all           # rewrite packages*.list files
```

The `config/packages*.list` files stay valid (fallback and CI contract) and are
generated from the layers. `make layers-check` runs `--check-all`.

## Adding a new edition

1. Create `config/layers/20-de-<desktop>/packages.list` (and `layer.env`).
2. Create `config/editions/<edition>.env` with `WOLF_FI_EDITION`,
   `WOLF_FI_EDITION_NAME`, `WOLF_FI_ISO_NAME`, `WOLF_FI_KERNEL`,
   `WOLF_FI_DESKTOP_ENV`, `WOLF_FI_PACKAGES_LIST` and `WOLF_FI_LAYERS`.
3. Add a sync mapping in `scripts/compose-edition.sh` (`EDITIONS`) and run
   `scripts/compose-edition.sh --sync <edition>`.
4. Add the ISO name and `max` size to the `Makefile` and a target
   `build-<edition>`, then run `make layers-check`.
5. Add the package list to `config/editions/` checks and a build workflow in
   `.github/workflows/`.

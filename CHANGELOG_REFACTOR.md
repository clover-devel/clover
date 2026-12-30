# Wolf-Fi OS - Refactor changelog (26.12.36)

This document summarizes the modular refactor of the Wolf-Fi repository:
shared library + unified CLI, backend/frontend separation, ecosystem
compatibility, layered ISO build and native `.deb` packaging with CI.
Every legacy command (`central-wolf-fi`, `wolf-fi-services`, `wolf-fi-init`,
`wolf-fi-look`, `wolf-fi-power`, `wolf-fi-thermal`, `wolf-fi-doctor`, `yogurt`,
all other `wolf-fi-*`) keeps working with its original flags and exit codes.

## 1. Central library and unified CLI (Phase 1)

### New package: `wolf-fi-core`

| File | Purpose |
|---|---|
| `/usr/lib/wolf-fi/libwolf_fi.sh` | Shell library: structured logging (JSON lines), POSIX exit codes, root check, privileged run (pkexec/sudo), init detection (`sysvinit`/`runit`/`unknown`), edition/profile detection, fun/sober policy, common flag parsing, JSON escape, ASCII logo |
| `/usr/lib/wolf-fi/wolf_fi_core/` | Python package: `errors` (exit codes, `Wolf-FiError`), `log` (structured logger with fallback), `edition` (edition/profile/init detection, fun policy), `actions` (action pack schema validation), `session` (X11/Wayland switch), `bridge` (GUI→backend subprocess bridge), `cli` (unified command) |
| `/usr/local/bin/wolf-fi` | Unified CLI: routes `wolf-fi <module>` to the existing `wolf-fi-*` tools |
| `/usr/share/wolf-fi/wolf-fi-logo.txt` | ASCII logo for `--fun` |
| `/usr/share/man/man8/wolf-fi.8` | Manual page |

`wolf-fi-core` is installed on every edition (base local packages in
`scripts/02-chroot-setup.sh`: Desktop, Lite, Server, Netinstall) and
`wolf-fi-magic` depends on it. The APT repository requires it too.

### Unified CLI

```bash
wolf-fi status [--json]              # edition, profile, init, kernel, tools
wolf-fi edition [--json]             # detected edition/profile
wolf-fi actions validate [PATH...]   # validate actions.d JSON schema
wolf-fi actions list|dirs            # list valid actions / pack directories
wolf-fi session status|x11|wayland   # SDDM session mode (X11 default)
wolf-fi compat status                # elogind/tmpfiles/sysusers readiness
wolf-fi --version | --help
wolf-fi <module> [args...]           # init, power, thermal, doctor, services,
                                    # look, zram, snapshot, update, welcome,
                                    # settings, central, hardware, firewall,
                                    # apparmor, enterprise, backup, migrate,
                                    # profile, dev, rescue, manual, am,
                                    # store/yogurt, sound, themes, conky, ...
```

Global flags: `--json`, `--dry-run`, `--text`, `--quiet`/`-q`, `--fun`,
`--no-color`. Unknown module names fall back to `wolf-fi-<name>` when that
command exists. Legacy tools are dispatched as wrappers and receive their
normal flags (`--dry-run`, `--text`); with `--json` the CLI returns a
structured envelope (`ok`, `tool`, `command`, `exit_code`, `stdout`, `stderr`,
and `data` when the tool emits JSON).

Exit codes (POSIX style): `0` ok, `1` error, `2` usage, `4` permission
required, `127` command not found.

### Logging

- Shell: `wolf_fi_log`/`wolf_fi_info`/`wolf_fi_warn`/`wolf_fi_error` append JSON
  lines to `/var/log/wolf-fi/wolf-fi.log` (falls back to user state dir).
- Python: `wolf_fi_core.log.Logger` writes JSON lines to
  `/var/log/wolf-fi/wolf-fi.log` (fallback `~/.local/state/wolf-fi/log` or
  `/tmp/wolf-fi-log-<uid>`).
- `wolf-fi` logs every command and backend dispatch.

### Fun vs sober

`--fun` shows the ASCII logo and colors only on the Desktop profile, when
stdout is a terminal and none of `--json`, `--quiet` or `--text` is set
(`WOLF_FI_FORCE_FUN=1` forces it for tests). Summit, Server, Netinstall and
Lite profiles stay strictly technical.

### Legacy compatibility

All existing executables remain in place. `wolf-fi` routes to them with the
same arguments and exit codes; nothing was removed or renamed. `wolf-fi-look`
and `wolf-fi-desktop-sync` also gain a `session` subcommand (see Phase 3).

## 2. Backend / GUI separation (Phase 2)

- `wolf_fi_core.bridge` runs backend tools as argv lists with `--json` and
  `--dry-run`; it elevates with `pkexec` only when `privilege="root"` and
  root is required (never for dry-run or status).
- `yogurt` CLI now supports `--json` for `search`, `info`, `list`, `updates`
  and for actions (returns `{ok, action, commands, exit_code, output}`;
  `--dry-run --json` only returns the planned commands). `yogurt-gui` keeps
  using `wolf-fi-magic-cmd` for command preview/execution and the shared
  `yogurt_core` backend module.
- Sucuri (`central-wolf-fi`) does not implement package/driver logic itself: it
  runs the backend tools and previews exact commands. It now imports the
  `wolf_fi_core.actions` schema validator in `load_external_actions()`.
- Schema validation for `/usr/share/wolf-fi/central/actions.d/`,
  `/etc/wolf-fi/central-actions.d/` and
  `~/.config/wolf-fi/central-actions.d/`:
  - packs are JSON arrays, or `{"schema": 1, "actions": [...]}`;
  - each action needs `id` (`^[a-z0-9][a-z0-9-]{1,40}$`), `title`, `desc`, a
    valid `cat`, known `profiles`, `pkgs` as a string list, and at least one
    of `tool`, `cmd`, `page`, `internal`;
  - unknown fields, duplicate ids and invalid types are rejected;
  - invalid packs are skipped by the Sucuri, so the window always opens;
  - CLI/CI: `wolf-fi actions validate --json`.

## 3. Ecosystem compatibility and sessions (Phase 3)

- `elogind` and `libpam-elogind` remain in every package list.
- New `config/packages-compat.list` lists the ecosystem compatibility
  packages (`elogind`, `libpam-elogind`, `systemd-standalone-tmpfiles`,
  `systemd-standalone-sysusers`). `scripts/02-chroot-setup.sh` installs each
  one only when the configured archive offers it (`apt-cache show`), so a
  mirror without them never breaks the ISO build. `wolf-fi compat status`
  reports installed/available state (also `--json`).
- `apt-guard` keeps blocking `systemd`, `systemd-sysv`, `systemd-resolved`,
  `libpam-systemd` and `snapd`; the standalone tmpfiles/sysusers binaries do
  not change PID 1 and are not blocked.
- SDDM sessions:
  - Plasma X11 (`plasmax11.desktop`) remains the default in
    `etc/sddm.conf.d/10-wolf-fi.conf` and Calamares.
  - New helper `wolf-fi-base-config:/usr/lib/wolf-fi/wolf-fi-session-mode`
    (manual page `wolf-fi-session-mode(8)`) switches between X11 and Wayland
    reversibly using `dpkg-divert` (`*.desktop` → `*.wolf-fi-disabled`), which
    keeps APT upgrades of `plasma-workspace` consistent; `--dry-run` previews,
    `--json` prints state. Sandbox tests use `WOLF_FI_ROOT`.
  - `wolf-fi session x11|wayland|status` (CLI), `wolf-fi-look session ...` and
    `wolf-fi-desktop-sync --session ...` expose the switch. The preinst/postrm
    of `wolf-fi-base-config` keep the same diversion and restore it on removal.

## 4. Declarative layered ISO build (Phase 4)

`config/layers/` is now the source of truth for packages:

```
config/layers/00-base-core/packages.list        # Devuan Excalibur + SysVinit + tools
config/layers/10-kernel-standard/packages.list  # backports current kernel
config/layers/10-kernel-lts/packages.list       # LTS kernel only (Summit/Server)
config/layers/20-de-plasma6/packages.list       # KDE Plasma 6
config/layers/20-de-trinity/packages.list       # Trinity Desktop (TDE)
config/layers/20-de-openbox/packages.list       # OpenBox + Polybar + LightDM
config/layers/20-headless-server/packages.list  # Servermaster
config/layers/25-netinstall/packages.list       # Netinstall live KDE
```

Each `config/editions/<edition>.env` declares `WOLF_FI_LAYERS`. `scripts/edition.sh`
composes layers into the package list at build time, so a fix in a shared
layer reaches every edition. `scripts/compose-edition.sh` provides:

```bash
scripts/compose-edition.sh desktop        # print composed packages
scripts/compose-edition.sh --check-all    # verify config/packages*.list
scripts/compose-edition.sh --sync-all     # regenerate packages*.list
```

The legacy `config/packages*.list` files remain valid (fallback + CI contract)
and are now generated from the layers. `make layers-check` runs `--check-all`.
The `Makefile` keeps every existing target (`build`, `build-summit`,
`build-server`, `build-netinstall`, `build-trinity`, `build-summit-trinity`,
`build-openbox`, `build-summit-openbox`, `build-all`) and adds
`build-edition EDITION=<name>` (dynamic ISO name/max size from the edition),
`layers-check`, `debs`, `actions-validate` and `lint`.

To add an edition: create a `config/layers/20-de-*` layer, a
`config/editions/<edition>.env` with `WOLF_FI_LAYERS`, add the edition to
`EDITIONS` in `scripts/compose-edition.sh`, run `--sync <edition>`, add the
target/ISO name to the `Makefile` and a workflow.

## 5. `.deb` packaging and CI/CD (Phase 5)

- All internal tools remain valid `.deb` packages built by
  `scripts/make-local-pkgs.sh` (`DEBIAN/control`, explicit dependencies,
  `conffiles`, executable bits, `Installed-Size`).
- New man pages: `wolf-fi(8)`, `wolf-fi-session-mode(8)`, `wolf-fi-init(8)`,
  `wolf-fi-doctor(8)`, `wolf-fi-services(8)`, `wolf-fi-look(8)`,
  `wolf-fi-power(8)`, `wolf-fi-thermal(8)`, `central-wolf-fi(8)`, `yogurt(1)`.
- New CI workflow `.github/workflows/lint.yml` with five jobs:
  1. shell: `bash -n`/`sh -n` and `shellcheck -S error` on all Shell scripts;
  2. python: syntax compile, `ruff` (or `flake8` fallback) and `pytest`
     (unittest fallback) on `tests/`;
  3. actions-json: `wolf-fi actions validate --json` plus JSON syntax check
     for every JSON file in `packaging/`;
  4. deb-build: builds every local `.deb` with `dpkg-deb`, checks metadata,
     `conffiles`, payload of `wolf-fi-core`, `compose-edition.sh --check-all`
     and `scripts/check-release.sh`;
  5. verify: existing `scripts/verify-repo.sh --no-iso`.
- Tests live in `tests/test_wolf_fi_core.py` (stdlib `unittest`, also run by
  `pytest`). `pyproject.toml` configures pytest and ruff.

## Adding modules or editions

### New CLI module

- If the tool is a `wolf-fi-*` executable, `wolf-fi <name>` already routes to
  it (alias or automatic `wolf-fi-<name>` fallback). To add a nicer alias, add
  an entry to `MODULES` in `packaging/wolf-fi-core/usr/lib/wolf-fi/wolf_fi_core/cli.py`.
- Shell tools can source `/usr/lib/wolf-fi/libwolf_fi.sh` for logging, root
  checks, init/edition detection and common flags.
- Python tools can import `wolf_fi_core` (`edition`, `log`, `errors`,
  `actions`, `bridge`, `session`) from `/usr/lib/wolf-fi`.
- Gate new features by edition with `wolf_fi_core.edition.detect_profile()` or
  `wolf_fi_ui.action_enabled()`; keep `--json` sober.

### New ISO edition

See `config/layers/README.md` and the Phase 4 steps above.

## Boot themes: EndeavourOS GRUB layout + Wolf-Fi Plymouth

### GRUB (default theme)

- `packaging/wolf-fi-base-config/boot/grub/themes/wolf-fi/` now uses the
  EndeavourOS GRUB2 theme layout and its 9-slice `select_*.png` and
  `terminal_box_*.png` assets (GPL-3.0, `LICENSE-endeavouros`), adapted to
  Wolf-Fi: Coast of Emerald `background.jpg` (1920x1080 baseline JPEG, GRUB
  SOF0 4:2:0), Wolf-Fi logo, Wolf-Fi OS branding, emerald `#35bfa4`
  accent and Zilla Slab fonts. The same theme is used on the ISO and on the
  installed system (`/boot/grub/themes/wolf-fi`, see
  `99-wolf-fi-branding.cfg`).
- `theme.txt` keeps every assertion required by `scripts/verify-repo.sh`.

### Plymouth (`wolf-fi-plymouth`)

- New package `packaging/wolf-fi-plymouth` (original Wolf-Fi theme at
  `/usr/share/plymouth/themes/wolf-fi`, no third-party logos or animation
  assets). Shows the Wolf-Fi logo, a text-drawn progress indicator and a
  rolling status log with the active init and its boot commands:
  - SysVinit: `sysvinit: running /etc/init.d/<service> start` (from
    `/etc/rcS.d` and `/etc/rc2.d`); Plymouth's lsb hook also sends the
    `Starting ...` messages from `/etc/init.d/*`;
  - runit: `runit: supervising /etc/service` and
    `runit: sv status /etc/service/<service>`.
- `usr/lib/wolf-fi/wolf-fi-plymouth-feed` sends the messages with
  `plymouth update --status="<init>: <message>"`; `/etc/init.d/wolf-fi-plymouth-status`
  (rcS) and `/etc/sv/wolf-fi-plymouth-status/run` start it. The initramfs
  script `zz-wolf-fi-plymouth-status` announces the init before switch_root.
- `plymouth` added to the 20-de-plasma6, 20-de-trinity, 20-de-openbox and
  25-netinstall layers (packages lists regenerated with
  `scripts/compose-edition.sh --sync-all`); `wolf-fi-plymouth` installed on
  desktop/lite ISO chroots in `scripts/02-chroot-setup.sh`; required in
  `scripts/build-repo.sh`. Server stays on text console.
- `wolf-fi-init set runit` links `/etc/service/wolf-fi-plymouth-status` when
  the package is installed. `make-local-pkgs.sh` keeps the runit run script
  and initramfs scripts executable.

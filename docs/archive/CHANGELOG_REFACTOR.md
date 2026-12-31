# Clover GNU/Linux - Refactor changelog (26.12.36)

This document summarizes the modular refactor of the Clover repository:
shared library + unified CLI, backend/frontend separation, ecosystem
compatibility, layered ISO build and native `.deb` packaging with CI.
Every legacy command (`central-clover`, `clover-services`, `clover-init`,
`clover-look`, `clover-power`, `clover-thermal`, `clover-doctor`, `yogurt`,
all other `clover-*`) keeps working with its original flags and exit codes.

## 1. Central library and unified CLI (Phase 1)

### New package: `clover-core`

| File | Purpose |
|---|---|
| `/usr/lib/clover/libclover.sh` | Shell library: structured logging (JSON lines), POSIX exit codes, root check, privileged run (pkexec/sudo), init detection (`sysvinit`/`runit`/`unknown`), edition/profile detection, fun/sober policy, common flag parsing, JSON escape, ASCII logo |
| `/usr/lib/clover/clover_core/` | Python package: `errors` (exit codes, `CloverError`), `log` (structured logger with fallback), `edition` (edition/profile/init detection, fun policy), `actions` (action pack schema validation), `session` (X11/Wayland switch), `bridge` (GUI→backend subprocess bridge), `cli` (unified command) |
| `/usr/local/bin/clover` | Unified CLI: routes `clover <module>` to the existing `clover-*` tools |
| `/usr/share/clover/clover-logo.txt` | ASCII logo for `--fun` |
| `/usr/share/man/man8/clover.8` | Manual page |

`clover-core` is installed on every edition (base local packages in
`scripts/02-chroot-setup.sh`: Desktop, Lite, Server, Netinstall) and
`clover-magic` depends on it. The APT repository requires it too.

### Unified CLI

```bash
clover status [--json]              # edition, profile, init, kernel, tools
clover edition [--json]             # detected edition/profile
clover actions validate [PATH...]   # validate actions.d JSON schema
clover actions list|dirs            # list valid actions / pack directories
clover session status|x11|wayland   # SDDM session mode (X11 default)
clover compat status                # elogind/tmpfiles/sysusers readiness
clover --version | --help
clover <module> [args...]           # init, power, thermal, doctor, services,
                                    # look, zram, snapshot, update, welcome,
                                    # settings, central, hardware, firewall,
                                    # apparmor, enterprise, backup, migrate,
                                    # profile, dev, rescue, manual, am,
                                    # store/yogurt, sound, themes, conky, ...
```

Global flags: `--json`, `--dry-run`, `--text`, `--quiet`/`-q`, `--fun`,
`--no-color`. Unknown module names fall back to `clover-<name>` when that
command exists. Legacy tools are dispatched as wrappers and receive their
normal flags (`--dry-run`, `--text`); with `--json` the CLI returns a
structured envelope (`ok`, `tool`, `command`, `exit_code`, `stdout`, `stderr`,
and `data` when the tool emits JSON).

Exit codes (POSIX style): `0` ok, `1` error, `2` usage, `4` permission
required, `127` command not found.

### Logging

- Shell: `clover_log`/`clover_info`/`clover_warn`/`clover_error` append JSON
  lines to `/var/log/clover/clover.log` (falls back to user state dir).
- Python: `clover_core.log.Logger` writes JSON lines to
  `/var/log/clover/clover.log` (fallback `~/.local/state/clover/log` or
  `/tmp/clover-log-<uid>`).
- `clover` logs every command and backend dispatch.

### Fun vs sober

`--fun` shows the ASCII logo and colors only on the Desktop profile, when
stdout is a terminal and none of `--json`, `--quiet` or `--text` is set
(`CLOVER_FORCE_FUN=1` forces it for tests). Summit, Server, Netinstall and
Lite profiles stay strictly technical.

### Legacy compatibility

All existing executables remain in place. `clover` routes to them with the
same arguments and exit codes; nothing was removed or renamed. `clover-look`
and `clover-desktop-sync` also gain a `session` subcommand (see Phase 3).

## 2. Backend / GUI separation (Phase 2)

- `clover_core.bridge` runs backend tools as argv lists with `--json` and
  `--dry-run`; it elevates with `pkexec` only when `privilege="root"` and
  root is required (never for dry-run or status).
- `yogurt` CLI now supports `--json` for `search`, `info`, `list`, `updates`
  and for actions (returns `{ok, action, commands, exit_code, output}`;
  `--dry-run --json` only returns the planned commands). `yogurt-gui` keeps
  using `clover-magic-cmd` for command preview/execution and the shared
  `yogurt_core` backend module.
- Sucuri (`central-clover`) does not implement package/driver logic itself: it
  runs the backend tools and previews exact commands. It now imports the
  `clover_core.actions` schema validator in `load_external_actions()`.
- Schema validation for `/usr/share/clover/central/actions.d/`,
  `/etc/clover/central-actions.d/` and
  `~/.config/clover/central-actions.d/`:
  - packs are JSON arrays, or `{"schema": 1, "actions": [...]}`;
  - each action needs `id` (`^[a-z0-9][a-z0-9-]{1,40}$`), `title`, `desc`, a
    valid `cat`, known `profiles`, `pkgs` as a string list, and at least one
    of `tool`, `cmd`, `page`, `internal`;
  - unknown fields, duplicate ids and invalid types are rejected;
  - invalid packs are skipped by the Sucuri, so the window always opens;
  - CLI/CI: `clover actions validate --json`.

## 3. Ecosystem compatibility and sessions (Phase 3)

- `elogind` and `libpam-elogind` remain in every package list.
- New `config/packages-compat.list` lists the ecosystem compatibility
  packages (`elogind`, `libpam-elogind`, `systemd-standalone-tmpfiles`,
  `systemd-standalone-sysusers`). `scripts/02-chroot-setup.sh` installs each
  one only when the configured archive offers it (`apt-cache show`), so a
  mirror without them never breaks the ISO build. `clover compat status`
  reports installed/available state (also `--json`).
- `apt-guard` keeps blocking `systemd`, `systemd-sysv`, `systemd-resolved`,
  `libpam-systemd` and `snapd`; the standalone tmpfiles/sysusers binaries do
  not change PID 1 and are not blocked.
- SDDM sessions:
  - Plasma X11 (`plasmax11.desktop`) remains the default in
    `etc/sddm.conf.d/10-clover.conf` and Calamares.
  - New helper `clover-base-config:/usr/lib/clover/clover-session-mode`
    (manual page `clover-session-mode(8)`) switches between X11 and Wayland
    reversibly using `dpkg-divert` (`*.desktop` → `*.clover-disabled`), which
    keeps APT upgrades of `plasma-workspace` consistent; `--dry-run` previews,
    `--json` prints state. Sandbox tests use `CLOVER_ROOT`.
  - `clover session x11|wayland|status` (CLI), `clover-look session ...` and
    `clover-desktop-sync --session ...` expose the switch. The preinst/postrm
    of `clover-base-config` keep the same diversion and restore it on removal.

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

Each `config/editions/<edition>.env` declares `CLOVER_LAYERS`. `scripts/edition.sh`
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
`config/editions/<edition>.env` with `CLOVER_LAYERS`, add the edition to
`EDITIONS` in `scripts/compose-edition.sh`, run `--sync <edition>`, add the
target/ISO name to the `Makefile` and a workflow.

## 5. `.deb` packaging and CI/CD (Phase 5)

- All internal tools remain valid `.deb` packages built by
  `scripts/make-local-pkgs.sh` (`DEBIAN/control`, explicit dependencies,
  `conffiles`, executable bits, `Installed-Size`).
- New man pages: `clover(8)`, `clover-session-mode(8)`, `clover-init(8)`,
  `clover-doctor(8)`, `clover-services(8)`, `clover-look(8)`,
  `clover-power(8)`, `clover-thermal(8)`, `central-clover(8)`, `yogurt(1)`.
- New CI workflow `.github/workflows/lint.yml` with five jobs:
  1. shell: `bash -n`/`sh -n` and `shellcheck -S error` on all Shell scripts;
  2. python: syntax compile, `ruff` (or `flake8` fallback) and `pytest`
     (unittest fallback) on `tests/`;
  3. actions-json: `clover actions validate --json` plus JSON syntax check
     for every JSON file in `packaging/`;
  4. deb-build: builds every local `.deb` with `dpkg-deb`, checks metadata,
     `conffiles`, payload of `clover-core`, `compose-edition.sh --check-all`
     and `scripts/check-release.sh`;
  5. verify: existing `scripts/verify-repo.sh --no-iso`.
- Tests live in `tests/test_clover_core.py` (stdlib `unittest`, also run by
  `pytest`). `pyproject.toml` configures pytest and ruff.

## Adding modules or editions

### New CLI module

- If the tool is a `clover-*` executable, `clover <name>` already routes to
  it (alias or automatic `clover-<name>` fallback). To add a nicer alias, add
  an entry to `MODULES` in `packaging/clover-core/usr/lib/clover/clover_core/cli.py`.
- Shell tools can source `/usr/lib/clover/libclover.sh` for logging, root
  checks, init/edition detection and common flags.
- Python tools can import `clover_core` (`edition`, `log`, `errors`,
  `actions`, `bridge`, `session`) from `/usr/lib/clover`.
- Gate new features by edition with `clover_core.edition.detect_profile()` or
  `clover_ui.action_enabled()`; keep `--json` sober.

### New ISO edition

See `config/layers/README.md` and the Phase 4 steps above.

## Boot themes: EndeavourOS GRUB layout + Clover Plymouth

### GRUB (default theme)

- `packaging/clover-base-config/boot/grub/themes/clover/` now uses the
  EndeavourOS GRUB2 theme layout and its 9-slice `select_*.png` and
  `terminal_box_*.png` assets (GPL-3.0, `LICENSE-endeavouros`), adapted to
  Clover: Coast of Emerald `background.jpg` (1920x1080 baseline JPEG, GRUB
  SOF0 4:2:0), Clover logo, Clover GNU/Linux branding, emerald `#35bfa4`
  accent and Zilla Slab fonts. The same theme is used on the ISO and on the
  installed system (`/boot/grub/themes/clover`, see
  `99-clover-branding.cfg`).
- `theme.txt` keeps every assertion required by `scripts/verify-repo.sh`.

### Plymouth (`clover-plymouth`)

- New package `packaging/clover-plymouth` (original Clover theme at
  `/usr/share/plymouth/themes/clover`, no third-party logos or animation
  assets). Shows the Clover logo, a text-drawn progress indicator and a
  rolling status log with the active init and its boot commands:
  - SysVinit: `sysvinit: running /etc/init.d/<service> start` (from
    `/etc/rcS.d` and `/etc/rc2.d`); Plymouth's lsb hook also sends the
    `Starting ...` messages from `/etc/init.d/*`;
  - runit: `runit: supervising /etc/service` and
    `runit: sv status /etc/service/<service>`.
- `usr/lib/clover/clover-plymouth-feed` sends the messages with
  `plymouth update --status="<init>: <message>"`; `/etc/init.d/clover-plymouth-status`
  (rcS) and `/etc/sv/clover-plymouth-status/run` start it. The initramfs
  script `zz-clover-plymouth-status` announces the init before switch_root.
- `plymouth` added to the 20-de-plasma6, 20-de-trinity, 20-de-openbox and
  25-netinstall layers (packages lists regenerated with
  `scripts/compose-edition.sh --sync-all`); `clover-plymouth` installed on
  desktop/lite ISO chroots in `scripts/02-chroot-setup.sh`; required in
  `scripts/build-repo.sh`. Server stays on text console.
- `clover-init set runit` links `/etc/service/clover-plymouth-status` when
  the package is installed. `make-local-pkgs.sh` keeps the runit run script
  and initramfs scripts executable.

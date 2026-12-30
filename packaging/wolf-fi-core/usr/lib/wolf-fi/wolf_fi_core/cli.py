"""Unified ``wolf-fi`` command line for Wolf-Fi OS.

Usage:
  wolf-fi <command> [options] [arguments...]
  wolf-fi init|power|thermal|doctor|services|look|zram|snapshot|update|...

Global options:
  --json       machine-readable JSON output (sober, no colors, no ASCII art)
  --dry-run    show the exact actions without changing anything
  --text       plain technical text output
  --quiet, -q  suppress non-error messages
  --fun        playful ASCII banner (Desktop default; Summit/Server stay sober)
  --no-fun     disable the ASCII banner in this command
  --no-color   disable ANSI colors
  --help, -h   show help
  --version, -V show version

The legacy commands (wolf-fi-*, central-wolf-fi, yogurt, ...) stay available
and keep their flags; ``wolf-fi <module>`` routes to them as thin dispatch
wrappers and keeps the same exit codes (POSIX: 0 ok, 1 error, 2 usage,
4 permission, 127 not found).
"""

import json
import os
import subprocess
import sys
from pathlib import Path

from . import APP_NAME, APP_VERSION, SCHEMA_VERSION
from . import actions as actions_mod
from . import edition as edition_mod
from . import i18n
from .errors import WolfFiError, ExitCode
from .log import Logger, resolve_log_dir
from .session import VALID_MODES, run_session_command

WOLF_FI_LIB_VERSION = "1.0.0"

# Module aliases -> legacy executable. Every existing command keeps working;
# the unified CLI only routes to it.
MODULES = {
    "init": "wolf-fi-init",
    "init-gui": "wolf-fi-init-gui",
    "power": "wolf-fi-power",
    "thermal": "wolf-fi-thermal",
    "doctor": "wolf-fi-doctor",
    "doctor-gui": "wolf-fi-doctor-gui",
    "services": "wolf-fi-services",
    "look": "wolf-fi-look",
    "keys": "wolf-fi-keys",
    "zram": "wolf-fi-zram",
    "snapshot": "wolf-fi-snapshot",
    "presnapshot": "wolf-fi-presnapshot",
    "update": "wolf-fi-update",
    "update-check": "wolf-fi-update-check",
    "welcome": "wolf-fi-welcome",
    "settings": "wolf-fi-settings",
    "central": "central-wolf-fi",
    "sucuri": "central-wolf-fi",
    "hardware": "wolf-fi-hardware",
    "firewall": "wolf-fi-firewall",
    "apparmor": "wolf-fi-apparmor",
    "enterprise": "wolf-fi-enterprise",
    "enterprise-gui": "wolf-fi-enterprise-gui",
    "backup": "wolf-fi-backup",
    "migrate": "wolf-fi-migrate",
    "migrate-lite": "wolf-fi-migrate-lite",
    "profile": "wolf-fi-profile",
    "dev": "wolf-fi-dev",
    "rescue": "wolf-fi-rescue",
    "manual": "wolf-fi-help",
    "am": "wolf-fi-am",
    "store": "yogurt",
    "yogurt": "yogurt",
    "store-gui": "yogurt-gui",
    "sound": "wolf-fi-sound",
    "themes": "wolf-fi-themes",
    "conky": "wolf-fi-conky",
    "safety": "wolf-fi-safety",
    "hardening": "wolf-fi-hardening",
    "sandbox": "wolf-fi-sandbox",
    "server": "wolf-fi-server",
    "desktop-sync": "wolf-fi-desktop-sync",
    "terminal": "wolf-fi-terminal",
    "browser": "wolf-fi-browser-selector",
    "language": "wolf-fi-language",
    "typography-sync": "wolf-fi-typography-sync",
    "wallpaper-sync": "wolf-fi-wallpaper-sync",
    "store-catalog": "wolf-fi-store-catalog",
    "gaming": "wolf-fi-gaming",
    "liquorix": "wolf-fi-liquorix",
    "trinity-session": "wolf-fi-trinity-session",
    "openbox-session": "wolf-fi-openbox-session",
    "netinstall": "wolf-fi-netinstall",
    "snapshot-gui": "wolf-fi-snapshot",
}

# Legacy tools that accept a given flag. Unknown tools receive both flags.
TOOL_TEXT_FLAGS = {
    "wolf-fi-init": False,
    "wolf-fi-power": True,
    "wolf-fi-thermal": True,
    "wolf-fi-doctor": True,
    "wolf-fi-services": True,
    "wolf-fi-look": True,
    "wolf-fi-zram": True,
    "wolf-fi-hardware": True,
    "central-wolf-fi": True,
    "yogurt": True,
    "wolf-fi-sound": True,
    "wolf-fi-themes": True,
    "wolf-fi-conky": True,
    "wolf-fi-enterprise": True,
    "wolf-fi-enterprise-gui": True,
    "wolf-fi-doctor-gui": True,
    "wolf-fi-help": True,
    "wolf-fi-snapshot": True,
    "wolf-fi-welcome": True,
    "wolf-fi-settings": True,
    "wolf-fi-backup": True,
    "wolf-fi-rescue": True,
    "wolf-fi-server": True,
    "wolf-fi-hardening": True,
    "wolf-fi-sandbox": True,
}
TOOL_JSON_FLAGS = {"wolf-fi-hardening", "wolf-fi-sandbox", "wolf-fi-presnapshot", "wolf-fi-keys"}

TEXT_FLAGS = ("--help", "-h", "--version", "-V", "--json", "--dry-run", "--text",
              "--quiet", "-q", "--fun", "--no-color")


def _parse_args(argv):
    opts = {
        "json": False, "dry_run": False, "text": False, "quiet": False,
        "fun": False, "no_fun": False, "no_color": False, "help": False,
        "version": False,
    }
    rest = []
    passthrough = False
    for arg in argv:
        if passthrough:
            rest.append(arg)
            continue
        if arg == "--":
            passthrough = True
            continue
        if arg in ("--json", "--dry-run", "--text", "--quiet", "-q", "--fun",
                   "--no-fun", "--no-color"):
            key = arg.lstrip("-").replace("-", "_")
            if arg == "-q":
                key = "quiet"
            opts[key] = True
            continue
        if arg in ("--help", "-h") and not rest:
            opts["help"] = True
            continue
        if arg in ("--version", "-V") and not rest:
            opts["version"] = True
            continue
        rest.append(arg)
    return opts, rest


def _repo_root():
    here = Path(__file__).resolve()
    for parent in here.parents:
        if (parent / "packaging").is_dir() and (parent / "config").is_dir():
            if (parent / "packaging" / "wolf-fi-core").is_dir():
                return parent
    return None


def _find_tool(name):
    env_dirs = os.environ.get("WOLF_FI_TOOL_PATH", "")
    dirs = [d for d in env_dirs.split(os.pathsep) if d]
    dirs.extend(["/usr/local/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin"])
    for folder in dirs:
        cand = os.path.join(folder, name)
        if os.path.isfile(cand) and os.access(cand, os.X_OK):
            return cand
    root = _repo_root()
    if root:
        for hit in sorted((root / "packaging").glob("*/usr/local/bin/" + name)):
            if hit.is_file():
                return str(hit)
        for hit in sorted((root / "scripts").glob(name)):
            if hit.is_file():
                return str(hit)
    found = None
    for folder in dirs:
        cand = os.path.join(folder, name)
        if os.path.isfile(cand):
            found = cand
            break
    return found


def _logo_file():
    candidates = []
    root = _repo_root()
    if root:
        candidates.append(root / "wolf-fi-ascii.txt")
    candidates.append(Path("/usr/share/wolf-fi/wolf-fi-ascii.txt"))
    for cand in candidates:
        if cand.is_file():
            return cand
    return None


def _print_logo(fun, no_color):
    if not fun:
        return
    logo = _logo_file()
    if logo:
        text = logo.read_text(encoding="utf-8", errors="replace").rstrip()
        if not no_color and sys.stdout.isatty():
            text = "\033[1;32m" + text + "\033[0m"
        print(text)
        print()
    else:
        print("  WOLF_FI GNU/Linux\n")


def _print_json(data):
    print(json.dumps(data, ensure_ascii=False, indent=2, sort_keys=False))


def _help_text():
    return (i18n._("Wolf-Fi OS - unified command (wolf-fi %s)") + """

Usage:
  wolf-fi <command> [options] [arguments...]
  wolf-fi --json status
  wolf-fi <module> --dry-run ...

Global options:
  --json        JSON output (sober, no colors, no ASCII art)
  --dry-run     show the exact actions, change nothing
  --text        plain technical text output
  --quiet, -q   suppress non-error messages
  --fun         ASCII art banner (Desktop default, interactive)
  --no-fun      disable the ASCII banner
  --no-color    disable ANSI colors
  --help, -h    show this help
  --version, -V show the version

""" + i18n._("Core commands:") + """
  status                  edition, profile, init, kernel and tool status
  edition                 detected edition and profile
  actions validate|list|schema validate/list central actions.d JSON packs or print the schema
  session status|x11|wayland  SDDM session mode (X11 default, Wayland optional)
  compat status           elogind/tmpfiles/sysusers ecosystem readiness

Module commands (route to the legacy tools, same flags and exit codes):
  init power thermal doctor services look keys zram snapshot presnapshot update welcome
  settings central hardware firewall apparmor enterprise backup migrate
  profile dev rescue manual am store yogurt sound themes conky safety
  hardening sandbox server desktop-sync terminal init-gui doctor-gui store-gui

Examples:
  wolf-fi doctor --text
  wolf-fi power --dry-run set balanced
  wolf-fi look dark --dry-run
  wolf-fi actions validate --json
  wolf-fi session wayland --dry-run
""") % APP_VERSION


def cmd_version(opts, _args, out):
    info = {
        "name": "wolf-fi",
        "version": APP_VERSION,
        "core": APP_NAME,
        "libwolf_fi": WOLF_FI_LIB_VERSION,
        "schema": SCHEMA_VERSION,
    }
    if opts["json"]:
        _print_json(info)
        return ExitCode.OK
    print("wolf-fi %s (wolf-fi-core %s, libwolf_fi %s)" % (APP_VERSION, APP_NAME, WOLF_FI_LIB_VERSION))
    return ExitCode.OK


def _collect_status():
    profile = edition_mod.detect_profile()
    edition = edition_mod.detect_edition()
    init_name = edition_mod.detect_init()
    tool_names = ["wolf-fi-init", "wolf-fi-power", "wolf-fi-thermal", "wolf-fi-doctor",
                  "wolf-fi-services", "wolf-fi-look", "wolf-fi-zram", "central-wolf-fi",
                  "yogurt", "wolf-fi-hardware", "wolf-fi-firewall", "wolf-fi-apparmor"]
    data = {
        "name": "wolf-fi",
        "version": APP_VERSION,
        "core": APP_NAME,
        "libwolf_fi": WOLF_FI_LIB_VERSION,
        "schema": SCHEMA_VERSION,
        "wolf_fi_version": edition_mod.read_version(APP_VERSION),
        "edition": edition,
        "profile": profile,
        "sober": edition_mod.is_sober(profile),
        "init": init_name,
        "init_freedom": ["sysvinit", "runit"],
        "systemd": "not used",
        "kernel": edition_mod.kernel_version(),
        "python": sys.version.split()[0],
        "log_dir": str(resolve_log_dir() or ""),
        "tools": {name: _find_tool(name) or "" for name in tool_names},
    }
    return data


def cmd_status(opts, _args, out):
    data = _collect_status()
    if opts["json"]:
        _print_json(data)
        return ExitCode.OK
    if opts["quiet"]:
        return ExitCode.OK
    fun = edition_mod.fun_allowed(
        profile=data["profile"], json_mode=False, quiet=opts["quiet"],
        text=opts["text"], fun_flag=opts["fun"], force=os.environ.get("WOLF_FI_FORCE_FUN") == "1",
        is_tty=sys.stdout.isatty(), no_fun=opts["no_fun"],
    )
    _print_logo(fun, opts["no_color"])
    print("Wolf-Fi %s (%s)" % (data["wolf_fi_version"], APP_NAME))
    print(i18n._("  edition:  %s") % data["edition"])
    print(i18n._("  profile:  %s") % data["profile"])
    print(i18n._("  init:     %s (sysvinit default, runit optional)") % data["init"])
    print(i18n._("  kernel:   %s") % data["kernel"])
    print(i18n._("  systemd:  not used"))
    print(i18n._("  log dir:  %s") % data["log_dir"])
    return ExitCode.OK


def cmd_edition(opts, _args, _out):
    data = _collect_status()
    fields = {
        "edition": data["edition"],
        "profile": data["profile"],
        "sober": data["sober"],
        "init": data["init"],
        "kernel": data["kernel"],
    }
    if opts["json"]:
        _print_json(fields)
        return ExitCode.OK
    if not opts["quiet"]:
        for key in ("edition", "profile", "sober", "init", "kernel"):
            print("%s=%s" % (key, str(fields[key]).lower() if isinstance(fields[key], bool) else fields[key]))
    return ExitCode.OK


def cmd_compat(opts, _args, _out):
    def pkg_installed(name):
        if not _find_tool("dpkg-query"):
            return None
        proc = subprocess.run(["dpkg-query", "-W", "-f=${Status}", name],
                              capture_output=True, text=True, check=False)
        return "install ok installed" in (proc.stdout or "")

    def pkg_available(name):
        if not _find_tool("apt-cache"):
            return None
        proc = subprocess.run(["apt-cache", "show", name], capture_output=True,
                              text=True, check=False)
        return proc.returncode == 0

    data = {}
    for name in ("elogind", "libpam-elogind", "systemd-standalone-tmpfiles",
                 "systemd-standalone-sysusers"):
        data[name] = {"installed": pkg_installed(name), "available": pkg_available(name)}
    def ready(name):
        item = data[name]
        return bool(item["installed"] or item["available"])

    data["flatpak_ready"] = (
        bool(data["elogind"]["installed"] or data["elogind"]["available"])
        and ready("systemd-standalone-tmpfiles")
        and ready("systemd-standalone-sysusers")
    )
    if opts["json"]:
        _print_json({"ok": True, "packages": data})
        return ExitCode.OK
    if not opts["quiet"]:
        for name in ("elogind", "libpam-elogind", "systemd-standalone-tmpfiles",
                     "systemd-standalone-sysusers"):
            item = data[name]
            state = "installed" if item["installed"] else ("available" if item["available"] else "missing")
            print("%s: %s" % (name, state))
    return ExitCode.OK


def _discover_actions_dirs():
    root = _repo_root()
    dirs = []
    if root and (root / "packaging" / "wolf-fi-magic" / "usr" / "share" / "wolf-fi"
                 / "central" / "actions.d").is_dir():
        dirs.append(root / "packaging" / "wolf-fi-magic" / "usr" / "share"
                    / "wolf-fi" / "central" / "actions.d")
    dirs.extend(actions_mod.schema_dirs())
    seen = set()
    unique = []
    for item in dirs:
        key = str(item)
        if key in seen or not Path(item).is_dir():
            continue
        seen.add(key)
        unique.append(item)
    return unique


def cmd_actions(opts, args, _out):
    sub = args[0] if args else "validate"
    rest = args[1:]
    if sub == "dirs":
        dirs = [str(d) for d in _discover_actions_dirs()]
        if opts["json"]:
            _print_json({"dirs": dirs})
        elif not opts["quiet"]:
            for item in dirs:
                print(item)
        return ExitCode.OK

    if sub == "list":
        reports = []
        for folder in _discover_actions_dirs():
            for path in sorted(Path(folder).glob("*.json")):
                reports.append(actions_mod.validate_action_file(path))
        loaded = []
        for folder in _discover_actions_dirs():
            for path in sorted(Path(folder).glob("*.json")):
                try:
                    data = actions_mod.load_pack(path)
                except actions_mod.ActionPackError:
                    continue
                items = data.get("actions") if isinstance(data, dict) else data
                if not isinstance(items, list):
                    continue
                for item in items:
                    if isinstance(item, dict) and item.get("id"):
                        loaded.append({
                            "id": item.get("id"),
                            "title": item.get("title", ""),
                            "cat": item.get("cat", "tools"),
                            "source": str(path),
                        })
        if opts["json"]:
            _print_json({"ok": True, "actions": loaded,
                         "errors": [r for r in reports if not r["ok"]]})
        elif not opts["quiet"]:
            for item in loaded:
                print("%-28s %s" % (item["id"], item["title"]))
        return ExitCode.OK

    if sub == "schema":
        try:
            schema = actions_mod.schema_document()
        except actions_mod.ActionPackError as exc:
            if opts["json"]:
                _print_json({"ok": False, "error": str(exc)})
            else:
                print("wolf-fi actions: %s" % exc, file=sys.stderr)
            return ExitCode.FAIL
        if opts["json"] or True:
            _print_json(schema)
        return ExitCode.OK

    if sub != "validate":
        print("wolf-fi actions: unknown subcommand: %s (use validate, list, dirs or schema)" % sub,
              file=sys.stderr)
        return ExitCode.USAGE

    if rest:
        reports = [actions_mod.validate_action_file(path) for path in rest]
    else:
        reports = actions_mod.validate_dirs(dirs=_discover_actions_dirs())
    ok = actions_mod.validate_all_action_packs(reports)
    if opts["json"]:
        _print_json({"ok": ok, "count": len(reports), "reports": reports})
    else:
        for report in reports:
            if report["ok"]:
                if not opts["quiet"]:
                    print("OK   %s (%d actions)" % (report["path"], report["actions"]))
            else:
                print("FAIL %s" % report["path"])
                for err in report["errors"]:
                    print("     %s" % err)
        if not reports and not opts["quiet"]:
            print("No action packs found.")
    return ExitCode.OK if ok else ExitCode.FAIL


def cmd_session(opts, args, _out):
    mode = args[0] if args else "status"
    if mode in ("--help", "-h"):
        print("Usage: wolf-fi session [status|x11|wayland] [--dry-run] [--json]")
        return ExitCode.OK
    if mode not in ("status",) + VALID_MODES:
        print("wolf-fi session: invalid mode: %s (use status, x11 or wayland)" % mode,
              file=sys.stderr)
        return ExitCode.USAGE
    privilege = "root" if mode in VALID_MODES else "auto"
    try:
        result = run_session_command(mode, dry_run=opts["dry_run"], privilege=privilege)
    except WolfFiError as exc:
        if opts["json"]:
            _print_json({"ok": False, **exc.to_dict()})
        else:
            print("wolf-fi session: %s" % exc.message, file=sys.stderr)
        return int(exc.code)

    if opts["json"]:
        _print_json(result)
    elif not opts["quiet"]:
        data = result.get("data") if isinstance(result.get("data"), dict) else {}
        if data:
            print("session=%s wayland_sessions=%s sddm_session=%s" % (
                data.get("mode", mode),
                data.get("wayland_sessions", "unknown"),
                data.get("sddm_session", "unknown"),
            ))
        elif result.get("stdout"):
            sys.stdout.write(result["stdout"])
    if not result["ok"] and not opts["json"] and result.get("stderr"):
        sys.stderr.write(result["stderr"])
        if not result["stderr"].endswith("\n"):
            sys.stderr.write("\n")
    return ExitCode.OK if result["ok"] else ExitCode.FAIL


def _tool_flags(tool, opts, args):
    flags = []
    if opts["dry_run"]:
        flags.append("--dry-run")
    if opts["json"] and tool in TOOL_JSON_FLAGS:
        flags.append("--json")
    if opts["text"] and TOOL_TEXT_FLAGS.get(tool, True):
        if tool == "wolf-fi-services" and args[:1] == ["status"] and len(args) == 1:
            pass
        else:
            flags.append("--text")
    return flags


def _dispatch_legacy(tool, opts, args, out, logger):
    exe = _find_tool(tool)
    if not exe:
        err = WolfFiError("tool not found: %s" % tool, ExitCode.NOT_FOUND,
                          "install the package that provides %s" % tool)
        if opts["json"]:
            _print_json({"ok": False, "tool": tool, "command": tool, **err.to_dict()})
        else:
            print("wolf-fi: %s" % err.message, file=sys.stderr)
        return int(err.code)
    flags = _tool_flags(tool, opts, args)
    argv = [exe] + list(args) + flags
    if opts["json"]:
        logger.info("dispatch backend", tool=tool, args=list(args), flags=flags)
        try:
            proc = subprocess.run(argv, capture_output=True, text=True, check=False)
        except OSError as exc:
            _print_json({"ok": False, "tool": tool, "command": argv, "error": str(exc),
                         "exit_code": int(ExitCode.FAIL)})
            return int(ExitCode.FAIL)
        data = None
        text = (proc.stdout or "").strip()
        if text.startswith("{") or text.startswith("["):
            try:
                data = json.loads(text)
            except ValueError:
                data = None
        payload = {
            "ok": proc.returncode == 0,
            "tool": tool,
            "command": argv,
            "dry_run": bool(opts["dry_run"]),
            "exit_code": proc.returncode,
            "stdout": proc.stdout or "",
            "stderr": proc.stderr or "",
        }
        if data is not None:
            payload["data"] = data
        _print_json(payload)
        return proc.returncode
    logger.info("dispatch backend", tool=tool, args=list(args), flags=flags)
    try:
        os.execv(exe, argv)
    except OSError as exc:
        print("wolf-fi: cannot run %s: %s" % (exe, exc), file=sys.stderr)
        return int(ExitCode.FAIL)
    return int(ExitCode.FAIL)


def main(argv=None):
    argv = list(sys.argv[1:] if argv is None else argv)
    opts, rest = _parse_args(argv)

    # The unified CLI logs to the JSON-lines file only; console output is
    # owned by each command (so text/JSON output stays clean).
    logger = Logger(tool="wolf-fi", json_mode=True, quiet=True,
                    color=False)

    if opts["version"]:
        return int(cmd_version(opts, [], None))

    if opts["help"] or not rest:
        fun = edition_mod.fun_allowed(
            profile=edition_mod.detect_profile(), json_mode=opts["json"],
            quiet=opts["quiet"], text=opts["text"], fun_flag=opts["fun"],
            force=os.environ.get("WOLF_FI_FORCE_FUN") == "1",
            is_tty=sys.stdout.isatty(), no_fun=opts["no_fun"],
        )
        _print_logo(fun, opts["no_color"])
        if opts["json"] and not rest:
            _print_json({"ok": True, "usage": _help_text().splitlines(),
                         "commands": sorted(list(MODULES) + ["status", "edition",
                                                             "actions", "session",
                                                             "compat", "version", "help"])})
        else:
            print(_help_text())
        return int(ExitCode.OK)

    command = rest[0]
    args = rest[1:]
    logger.info("command", command=command, args=args, dry_run=opts["dry_run"])

    if command in ("help", "?"):
        print(_help_text())
        return int(ExitCode.OK)
    if command == "version":
        return int(cmd_version(opts, args, None))
    if command == "status":
        return int(cmd_status(opts, args, None))
    if command == "edition":
        return int(cmd_edition(opts, args, None))
    if command == "compat":
        return int(cmd_compat(opts, args, None))
    if command == "actions":
        return int(cmd_actions(opts, args, None))
    if command == "session":
        return int(cmd_session(opts, args, None))

    tool = MODULES.get(command)
    if not tool:
        if command.startswith("wolf-fi-") or "/" in command:
            tool = command
        else:
            candidate = "wolf-fi-" + command
            if _find_tool(candidate):
                tool = candidate
    if not tool:
        err = WolfFiError("unknown command: %s" % command, ExitCode.USAGE,
                          "run: wolf-fi --help")
        if opts["json"]:
            _print_json({"ok": False, **err.to_dict()})
        else:
            print("wolf-fi: %s" % err.message, file=sys.stderr)
        return int(err.code)
    return int(_dispatch_legacy(tool, opts, args, None, logger))


if __name__ == "__main__":
    sys.exit(main())

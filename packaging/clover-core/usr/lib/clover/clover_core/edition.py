"""Edition, profile and init detection for Clover GNU/Linux.

The logic mirrors /usr/lib/clover/libclover.sh and clover_ui.detect_profile so
the CLI, the tools and the GUIs agree on the edition and on the output policy:

- Desktop editions keep the friendly/playful identity (``--fun`` banner).
- Summit (LTS), Server and all machine-readable modes (``--json``,
  ``--quiet``, ``--text``) are strictly sober and technical.
- Init freedom: only sysvinit (default) and runit (optional) are known.
  systemd is never required or probed for activation.
"""

import os
from pathlib import Path

PROFILES = ("desktop", "summit", "server", "netinstall", "trinity", "openbox")
EDITIONS = (
    "desktop",
    "summit",
    "server",
    "netinstall",
    "trinity",
    "summit-trinity",
    "openbox",
    "summit-openbox",
)
SOBER_PROFILES = ("summit", "server", "netinstall", "trinity", "openbox")
RELEASE_FILES = ("/etc/clover-release", "/etc/os-release", "/etc/clover/edition")


def parse_key_values(text):
    """Parse KEY=value / KEY="value" lines into a dict."""
    data = {}
    for raw in text.splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if "=" not in line:
            if line and "EDITION" not in data:
                data["EDITION"] = line
            continue
        key, value = line.split("=", 1)
        key = key.strip()
        value = value.strip().strip('"').strip("'")
        if key:
            data[key] = value
    return data


def read_release(paths=None):
    """Read edition metadata from Clover release files (first match wins)."""
    merged = {}
    for path in paths or RELEASE_FILES:
        p = Path(path)
        try:
            if p.is_file():
                for key, value in parse_key_values(p.read_text(encoding="utf-8", errors="replace")).items():
                    merged.setdefault(key, value)
        except OSError:
            continue
    return merged


def normalize_profile(value):
    value = (value or "").strip().lower()
    if value in PROFILES:
        return value
    if value in ("summit-trinity", "summit-openbox", "desktop"):
        return "summit" if value.startswith("summit") else "desktop"
    if value.startswith("summit"):
        return "summit"
    if value.startswith("server"):
        return "server"
    if value.startswith("netinstall"):
        return "netinstall"
    if value.startswith("trinity"):
        return "trinity"
    if value.startswith("openbox"):
        return "openbox"
    return None


def detect_profile(data=None, env=None):
    """Detect the edition profile; safe default is desktop."""
    env = os.environ if env is None else env
    for key in ("CLOVER_PROFILE", "CLOVER_EDITION"):
        found = normalize_profile(env.get(key, ""))
        if found:
            return found
    data = read_release() if data is None else data
    hints = " ".join(
        str(data.get(key, ""))
        for key in ("CLOVER_EDITION", "EDITION", "EDITION_KIND", "NAME", "PRETTY_NAME")
    ).lower()
    for name in ("netinstall", "summit", "server", "trinity", "openbox"):
        if name in hints:
            return name
    if not data.get("CLOVER_EDITION") and not data.get("EDITION"):
        if os.path.isfile("/usr/local/bin/clover-server") and not os.path.isfile("/usr/bin/systemsettings"):
            return "server"
    return "desktop"


def detect_edition(data=None, env=None):
    """Detect the concrete edition name (desktop, summit, trinity, ...)."""
    env = os.environ if env is None else env
    value = str(env.get("CLOVER_EDITION", "")).strip().lower()
    if value in EDITIONS:
        return value
    data = read_release() if data is None else data
    raw = str(data.get("CLOVER_EDITION", data.get("EDITION", ""))).strip().lower()
    if raw in EDITIONS:
        return raw
    hints = " ".join(str(data.get(k, "")) for k in ("NAME", "PRETTY_NAME", "CLOVER_EDITION")).lower()
    if "summit" in hints and "trinity" in hints:
        return "summit-trinity"
    if "summit" in hints and "openbox" in hints:
        return "summit-openbox"
    if "summit" in hints:
        return "summit"
    if "trinity" in hints:
        return "trinity"
    if "openbox" in hints:
        return "openbox"
    if "server" in hints:
        return "server"
    if "netinstall" in hints:
        return "netinstall"
    return "desktop"


def detect_init(proc_comm=None, proc_cmdline=None):
    """Return sysvinit, runit or unknown. Never returns systemd as active."""
    if proc_comm is None:
        try:
            proc_comm = Path("/proc/1/comm").read_text(encoding="utf-8", errors="replace").strip()
        except OSError:
            proc_comm = ""
    if proc_cmdline is None:
        try:
            proc_cmdline = Path("/proc/cmdline").read_text(encoding="utf-8", errors="replace")
        except OSError:
            proc_cmdline = ""
    if "init=/sbin/runit-init" in (proc_cmdline or ""):
        return "runit"
    if proc_comm in ("runit", "runit-init"):
        return "runit"
    if proc_comm in ("init", "sysvinit"):
        return "sysvinit"
    return "unknown"


def fun_allowed(profile="desktop", json_mode=False, quiet=False, text=False,
                fun_flag=False, force=False, is_tty=True, no_fun=False):
    """Fun ASCII banner policy.

    Enabled by default for interactive Desktop output; disabled in Summit,
    Server, machine-readable modes and when the user passes --no-fun.
    """
    if no_fun or json_mode or quiet or text:
        return False
    if profile in SOBER_PROFILES:
        return False
    if force:
        return True
    if not is_tty:
        return False
    return bool(fun_flag) or profile == "desktop"


def is_sober(profile):
    return profile in SOBER_PROFILES


def kernel_version():
    try:
        return os.uname().release
    except OSError:
        return "unknown"


def read_version(default="26.12.40"):
    """Read CLOVER_VERSION from /etc/clover-release or nearby VERSION."""
    data = read_release(("/etc/clover-release",))
    version = data.get("CLOVER_VERSION", "")
    if version:
        return version
    for parent in Path(__file__).resolve().parents:
        candidate = parent / "VERSION"
        if candidate.is_file():
            for line in candidate.read_text(encoding="utf-8", errors="replace").splitlines():
                if line.startswith("CLOVER_VERSION="):
                    return line.split("=", 1)[1].strip().strip('"')
    return default

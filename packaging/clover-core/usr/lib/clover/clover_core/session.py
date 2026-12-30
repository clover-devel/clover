"""Reversible Plasma X11 / Wayland session mode for SDDM.

Plasma X11 (plasmax11.desktop) is the default Clover session. Wayland
sessions shipped by plasma-workspace are hidden from SDDM by moving them to
``*.clover-disabled`` through dpkg-divert, which keeps ``apt`` upgrades
consistent. This module exposes a clean, reversible switch:

  clover session status
  clover session x11 [--dry-run]
  clover session wayland [--dry-run]

The actual file operations live in the ``clover-session-mode`` helper from
clover-base-config so the preinst/postrm maintainer scripts and the CLI share
one implementation. Tests can point CLOVER_SESSION_HELPER at a fixture.
"""

import json
import os
import subprocess
from pathlib import Path

from .errors import CloverError, ExitCode

VALID_MODES = ("x11", "wayland")
DEFAULT_SDDM_CONF = "/etc/sddm.conf.d/10-clover.conf"
DEFAULT_STATE = "/etc/clover/session-mode"
HELPER_CANDIDATES = (
    "/usr/lib/clover/clover-session-mode",
)


def find_helper():
    """Locate the session helper (installed, repository or CLOVER_SESSION_HELPER)."""
    override = os.environ.get("CLOVER_SESSION_HELPER")
    if override and os.path.isfile(override):
        return override
    for cand in HELPER_CANDIDATES:
        if os.path.isfile(cand) and os.access(cand, os.X_OK):
            return cand
    here = Path(__file__).resolve()
    for parent in here.parents:
        for rel in (
            Path("packaging/clover-base-config/usr/lib/clover/clover-session-mode"),
            Path("usr/lib/clover/clover-session-mode"),
        ):
            cand = parent / rel
            if cand.is_file():
                return str(cand)
    return None


def _find_tool(name):
    env_dirs = os.environ.get("CLOVER_TOOL_PATH", "")
    dirs = [d for d in env_dirs.split(os.pathsep) if d] + ["/usr/local/bin", "/usr/bin", "/bin"]
    for folder in dirs:
        cand = os.path.join(folder, name)
        if os.path.isfile(cand) and os.access(cand, os.X_OK):
            return cand
    return None


def run_session_command(mode, dry_run=False, privilege="auto", helper=None):
    """Invoke the session helper and return a result dict.

    The helper prints JSON when called with ``--json``. The function elevates
    with pkexec only when changing the mode is required and the user is not
    root (or when the helper reports it needs root). ``status`` never elevates.
    """
    helper = helper or find_helper()
    if not helper:
        raise CloverError("clover-session-mode helper not found", ExitCode.NOT_FOUND,
                          "install clover-base-config")
    cmd = [helper, mode]
    if dry_run:
        cmd.append("--dry-run")
    cmd.append("--json")
    if privilege == "root" and os.geteuid() != 0 and not dry_run and mode != "status":
        pkexec = _find_tool("pkexec")
        sudo = _find_tool("sudo")
        if pkexec:
            cmd = [pkexec] + cmd
        elif sudo:
            cmd = [sudo] + cmd
        else:
            raise CloverError("root is required to change the session mode", ExitCode.PERMISSION)
    proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
    data = None
    text = (proc.stdout or "").strip()
    if text:
        try:
            data = json.loads(text)
        except ValueError:
            data = None
    result = {
        "ok": proc.returncode == 0,
        "mode": mode,
        "dry_run": bool(dry_run),
        "exit_code": proc.returncode,
        "stdout": proc.stdout or "",
        "stderr": proc.stderr or "",
        "data": data,
    }
    if proc.returncode != 0 and data is None:
        result["error"] = (proc.stderr or proc.stdout or "session helper failed").strip()
    return result

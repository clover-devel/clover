"""Structured bridge between GUIs and the Wolf-Fi CLI backend.

Graphical front-ends must not implement business logic (package installs,
driver changes, zram, power, session changes). They call a backend command
with ``--json`` (and ``--dry-run`` to preview), through an argv list, and
elevate with pkexec only when root is strictly required.
"""

import json
import os
import shutil
import subprocess

from .errors import WolfFiError, ExitCode


def find_tool(name, extra_dirs=None):
    """Find a Wolf-Fi backend command (installed or in the repository tree)."""
    if os.path.sep in name:
        if os.path.isfile(name) and os.access(name, os.X_OK):
            return name
        return None
    dirs = []
    for item in (extra_dirs or []):
        dirs.append(item)
    env_dirs = os.environ.get("WOLF_FI_TOOL_PATH", "")
    for item in env_dirs.split(os.pathsep):
        if item:
            dirs.append(item)
    dirs.extend(["/usr/local/bin", "/usr/bin", "/bin"])
    for folder in dirs:
        cand = os.path.join(folder, name)
        if os.path.isfile(cand) and os.access(cand, os.X_OK):
            return cand
    return shutil.which(name)


def build_command(tool, args=None, json_mode=True, dry_run=False, privilege="never"):
    """Build the argv list for a backend call.

    privilege:
      "never"  run as the current user
      "root"   require root; wrap with pkexec when not root
      "auto"   do not wrap here (the backend decides)
    """
    args = list(args or [])
    exe = find_tool(tool)
    if not exe:
        raise WolfFiError("backend command not found: %s" % tool, ExitCode.NOT_FOUND,
                          "install the package that provides %s" % tool)
    cmd = [exe] + args
    if json_mode and "--json" not in cmd:
        cmd.append("--json")
    if dry_run and "--dry-run" not in cmd:
        cmd.append("--dry-run")
    if privilege == "root" and os.geteuid() != 0 and not dry_run:
        if shutil.which("pkexec"):
            cmd = ["pkexec"] + cmd
        elif shutil.which("sudo"):
            cmd = ["sudo"] + cmd
        else:
            raise WolfFiError("root is required but pkexec/sudo is missing", ExitCode.PERMISSION,
                              "run the command as root")
    return cmd


def run_backend(tool, args=None, json_mode=True, dry_run=False, privilege="never",
                timeout=120, check=False):
    """Run a Wolf-Fi backend and return a structured result dict."""
    cmd = build_command(tool, args, json_mode, dry_run, privilege)
    try:
        proc = subprocess.run(
            cmd, capture_output=True, text=True, timeout=timeout, check=False,
        )
    except FileNotFoundError as exc:
        raise WolfFiError("cannot run %s: %s" % (tool, exc), ExitCode.NOT_FOUND) from exc
    except subprocess.TimeoutExpired as exc:
        raise WolfFiError("backend timed out: %s" % tool, ExitCode.FAIL) from exc
    result = {
        "ok": proc.returncode == 0,
        "command": cmd,
        "exit_code": proc.returncode,
        "stdout": proc.stdout or "",
        "stderr": proc.stderr or "",
        "data": None,
    }
    text = (proc.stdout or "").strip()
    if text.startswith("{") or text.startswith("["):
        try:
            result["data"] = json.loads(text)
        except ValueError:
            result["data"] = None
    if check and proc.returncode != 0:
        raise WolfFiError(
            "backend failed (%s): %s" % (tool, (proc.stderr or proc.stdout or "").strip()),
            proc.returncode,
        )
    return result

"""Structured logging shared by Wolf-Fi Python tools.

Every event is appended as one JSON line to the Wolf-Fi log file
(``/var/log/wolf-fi/wolf-fi.log`` by default). When the directory is not
writable the logger falls back to the user state directory, so tools never
crash because of logging. Text output stays concise and follows ``--json``,
``--quiet`` and ``--text``.
"""

import json
import os
import pwd
import sys
import time
from pathlib import Path

DEFAULT_LOG_DIR = "/var/log/wolf-fi"
DEFAULT_LOG_NAME = "wolf-fi.log"

_LEVELS = {"debug": 10, "info": 20, "warn": 30, "error": 40}


def _writable_dir(path):
    path = Path(path)
    try:
        path.mkdir(parents=True, exist_ok=True)
        probe = path / ".wolf-fi-write-test"
        probe.write_text("", encoding="utf-8")
        probe.unlink()
        return path
    except OSError:
        return None


def resolve_log_dir(explicit=None):
    """Return the first writable log directory, or None."""
    candidates = []
    if explicit:
        candidates.append(explicit)
    env_dir = os.environ.get("WOLF_FI_LOG_DIR")
    if env_dir and env_dir not in candidates:
        candidates.append(env_dir)
    candidates.append(DEFAULT_LOG_DIR)
    state = os.environ.get("XDG_STATE_HOME")
    if not state:
        state = os.path.join(os.path.expanduser("~"), ".local", "state")
    candidates.append(os.path.join(state, "wolf-fi", "log"))
    uid = os.geteuid()
    candidates.append(os.path.join("/tmp", "wolf-fi-log-%d" % uid))
    for cand in candidates:
        found = _writable_dir(cand)
        if found is not None:
            return found
    return None


class Logger:
    """Small structured logger (file JSON lines + optional console)."""

    def __init__(self, tool="wolf-fi", json_mode=False, quiet=False, color=False, log_dir=None):
        self.tool = tool
        self.json_mode = bool(json_mode)
        self.quiet = bool(quiet)
        self.color = bool(color)
        self._dir = resolve_log_dir(log_dir)
        self._file = (self._dir / DEFAULT_LOG_NAME) if self._dir else None
        self._threshold = _LEVELS["debug"] if os.environ.get("WOLF_FI_DEBUG") == "1" else _LEVELS["info"]

    def _write_file(self, level, message, fields):
        if not self._file:
            return
        record = {
            "ts": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
            "level": level,
            "tool": self.tool,
            "pid": os.getpid(),
            "user": _user_name(),
            "message": str(message),
        }
        if fields:
            record["fields"] = fields
        try:
            with self._file.open("a", encoding="utf-8") as handle:
                handle.write(json.dumps(record, ensure_ascii=False) + "\n")
        except OSError:
            pass

    def log(self, level, message, **fields):
        if _LEVELS.get(level, 20) < self._threshold:
            return
        self._write_file(level, message, fields)
        if self.json_mode:
            return
        if self.quiet and level != "error":
            return
        stream = sys.stderr if level in ("error", "warn", "debug") else sys.stdout
        prefix = {
            "debug": "[wolf-fi] debug:",
            "info": "[wolf-fi]",
            "warn": "[wolf-fi] aviso:",
            "error": "[wolf-fi] erro:",
        }.get(level, "[wolf-fi]")
        print("%s %s" % (prefix, message), file=stream)

    def debug(self, message, **fields):
        self.log("debug", message, **fields)

    def info(self, message, **fields):
        self.log("info", message, **fields)

    def warn(self, message, **fields):
        self.log("warn", message, **fields)

    def error(self, message, **fields):
        self.log("error", message, **fields)


def _user_name():
    try:
        return pwd.getpwuid(os.geteuid()).pw_name
    except (KeyError, OSError):
        return os.environ.get("USER", "unknown")

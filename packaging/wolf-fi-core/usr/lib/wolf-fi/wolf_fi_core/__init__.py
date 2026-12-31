"""wolf_fi_core - shared Python backend for Wolf-Fi OS tools.

This package holds the logic shared by the unified ``wolf-fi`` command and the
Wolf-Fi graphical front-ends:

- ``errors``   POSIX exit codes and Wolf-FiError
- ``log``      structured logging (text or JSON lines)
- ``edition``  edition/profile and init detection, sober/fun policy
- ``actions``  schema validation for central actions.d JSON packs
- ``session``  reversible Plasma X11 / Wayland session switch for SDDM
- ``bridge``   structured subprocess bridge between GUIs and the CLI backend
- ``cli``      unified ``wolf-fi`` command implementation
"""

__all__ = [
    "errors",
    "log",
    "edition",
    "actions",
    "session",
    "bridge",
    "cli",
]

APP_NAME = "wolf-fi-core"
APP_VERSION = "27.01.11~alfa"
SCHEMA_VERSION = 1

"""clover_core - shared Python backend for Clover GNU/Linux tools.

This package holds the logic shared by the unified ``clover`` command and the
Clover graphical front-ends:

- ``errors``   POSIX exit codes and CloverError
- ``log``      structured logging (text or JSON lines)
- ``edition``  edition/profile and init detection, sober/fun policy
- ``actions``  schema validation for central actions.d JSON packs
- ``session``  reversible Plasma X11 / Wayland session switch for SDDM
- ``bridge``   structured subprocess bridge between GUIs and the CLI backend
- ``cli``      unified ``clover`` command implementation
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

APP_NAME = "clover-core"
APP_VERSION = "27.01.7~alfa"
SCHEMA_VERSION = 1

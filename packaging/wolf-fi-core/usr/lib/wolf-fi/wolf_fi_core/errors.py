"""POSIX exit codes and the base exception for Wolf-Fi tools."""

from enum import IntEnum


class ExitCode(IntEnum):
    """Exit codes shared by every Wolf-Fi CLI and backend module."""

    OK = 0
    FAIL = 1
    USAGE = 2
    PERMISSION = 4
    NOT_FOUND = 127


class WolfFiError(Exception):
    """Error with a stable exit code and an optional suggested action."""

    def __init__(self, message, code=ExitCode.FAIL, hint=""):
        super().__init__(message)
        self.message = str(message)
        self.code = int(code)
        self.hint = str(hint)

    def to_dict(self):
        return {
            "error": self.message,
            "exit_code": self.code,
            "hint": self.hint,
        }

"""Schema validation for dynamic Sucuri (central) action packs.

Action packs live in:
  /usr/share/wolf-fi/central/actions.d/*.json
  /etc/wolf-fi/central-actions.d/*.json
  ~/.config/wolf-fi/central-actions.d/*.json

Each file is a JSON array of action objects (or an object with
``{"schema": 1, "actions": [...]}``). This module validates the schema so a
broken pack never crashes the Sucuri window and so CI can check every pack.
"""

import json
import os
import re
from pathlib import Path

ACTION_ID_RE = re.compile(r"^[a-z0-9][a-z0-9-]{1,40}$")
CATEGORIES = (
    "home", "apps", "hardware", "software", "appearance", "everyone",
    "system", "network", "security", "enterprise", "settings", "tools",
)
PROFILES = (
    "desktop", "summit", "server", "netinstall",
    "trinity", "openbox", "summit-trinity", "summit-openbox",
    "lite", "summit-lite",
)
REQUIRED_FIELDS = ("id", "title", "desc")
ALLOWED_FIELDS = {
    "id", "title", "title_pt", "desc", "desc_pt", "badge", "badge_pt",
    "cat", "icon", "pkgs", "profiles", "tool", "cmd", "page", "internal",
    "user", "live_only",
}
STRING_FIELDS = (
    "id", "title", "title_pt", "desc", "desc_pt", "badge", "badge_pt",
    "cat", "icon", "tool", "cmd", "page", "internal",
)


class ActionPackError(ValueError):
    """Raised when an action pack cannot be loaded at all."""


def schema_dirs(repo_root=None):
    """Return the action pack directories in load order."""
    dirs = []
    if repo_root:
        dirs.append(Path(repo_root) / "packaging" / "wolf-fi-magic"
                    / "usr" / "share" / "wolf-fi" / "central" / "actions.d")
    dirs.extend([
        Path("/usr/share/wolf-fi/central/actions.d"),
        Path("/etc/wolf-fi/central-actions.d"),
        Path(os.environ.get("XDG_CONFIG_HOME", os.path.expanduser("~/.config")))
        / "wolf-fi" / "central-actions.d",
    ])
    return dirs


def _is_nonempty_str(value):
    return isinstance(value, str) and bool(value.strip())


def _validate_action(action, index, source, categories, profiles):
    errors = []
    if not isinstance(action, dict):
        return ["%s[%d]: action must be an object" % (source, index)]

    for field in REQUIRED_FIELDS:
        if field not in action:
            errors.append("%s[%d]: missing required field '%s'" % (source, index, field))
        elif not _is_nonempty_str(action[field]):
            errors.append("%s[%d]: field '%s' must be a non-empty string" % (source, index, field))

    action_id = action.get("id")
    if isinstance(action_id, str) and action_id and not ACTION_ID_RE.match(action_id):
        errors.append("%s[%d]: id '%s' must match %s" % (source, index, action_id, ACTION_ID_RE.pattern))

    unknown = sorted(set(action) - ALLOWED_FIELDS)
    if unknown:
        errors.append("%s[%d]: unknown field(s): %s" % (source, index, ", ".join(unknown)))

    for field in STRING_FIELDS:
        if field in action and action[field] is not None and not isinstance(action[field], str):
            errors.append("%s[%d]: field '%s' must be a string" % (source, index, field))

    if "cat" in action and action["cat"] not in categories:
        errors.append("%s[%d]: unknown category '%s'" % (source, index, action["cat"]))

    if "pkgs" in action:
        pkgs = action["pkgs"]
        if not isinstance(pkgs, list) or any(not isinstance(p, str) or not p.strip() for p in pkgs):
            errors.append("%s[%d]: 'pkgs' must be a list of package names" % (source, index))

    if "profiles" in action:
        profs = action["profiles"]
        if not isinstance(profs, list) or any(p not in profiles for p in profs):
            errors.append(
                "%s[%d]: 'profiles' must be a list of: %s" % (source, index, ", ".join(profiles))
            )

    if "user" in action and not isinstance(action["user"], bool):
        errors.append("%s[%d]: 'user' must be a boolean" % (source, index))
    if "live_only" in action and not isinstance(action["live_only"], bool):
        errors.append("%s[%d]: 'live_only' must be a boolean" % (source, index))

    tool = action.get("tool")
    if isinstance(tool, str) and tool.startswith("/") and ".." in tool.split("/"):
        errors.append("%s[%d]: 'tool' path must not contain '..'" % (source, index))

    has_runner = any(action.get(k) for k in ("tool", "cmd", "page", "internal"))
    if not has_runner:
        errors.append("%s[%d]: action needs one of: tool, cmd, page, internal" % (source, index))

    return errors


def validate_action_pack(data, source="<memory>", categories=None, profiles=None):
    """Validate one decoded pack. Returns a list of human-readable errors."""
    categories = tuple(categories or CATEGORIES)
    profiles = tuple(profiles or PROFILES)

    if isinstance(data, dict):
        schema = data.get("schema", 1)
        if schema != 1:
            return ["%s: unsupported pack schema version %r (expected 1)" % (source, schema)]
        if "actions" not in data:
            return ["%s: object pack must contain an 'actions' array" % source]
        data = data["actions"]
    if not isinstance(data, list):
        return ["%s: action pack must be a JSON array" % source]

    errors = []
    seen = set()
    for index, action in enumerate(data):
        errors.extend(_validate_action(action, index, source, categories, profiles))
        if isinstance(action, dict):
            action_id = action.get("id")
            if isinstance(action_id, str):
                if action_id in seen:
                    errors.append("%s[%d]: duplicate id '%s'" % (source, index, action_id))
                seen.add(action_id)
    return errors


def schema_path():
    """Return the installed or repository path of the action pack schema."""
    candidates = [
        Path("/usr/share/wolf-fi/schemas/actions-pack.schema.json"),
    ]
    here = Path(__file__).resolve()
    for parent in here.parents:
        candidates.append(parent / "share" / "wolf-fi" / "schemas" / "actions-pack.schema.json")
        candidates.append(parent / "packaging" / "wolf-fi-core" / "usr" / "share"
                          / "wolf-fi" / "schemas" / "actions-pack.schema.json")
    for cand in candidates:
        if cand.is_file():
            return cand
    return None


def schema_document():
    """Load the JSON Schema document (raises ActionPackError if missing)."""
    path = schema_path()
    if path is None:
        raise ActionPackError("actions schema file not found")
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        raise ActionPackError("cannot load actions schema: %s" % exc) from exc


def load_pack(path):
    """Load and decode one action pack. Raises ActionPackError on failure."""
    path = Path(path)
    try:
        text = path.read_text(encoding="utf-8")
    except OSError as exc:
        raise ActionPackError("%s: cannot read file: %s" % (path, exc)) from exc
    try:
        return json.loads(text)
    except ValueError as exc:
        raise ActionPackError("%s: invalid JSON: %s" % (path, exc)) from exc


def validate_action_file(path, categories=None, profiles=None):
    """Validate a single file. Returns a report dict."""
    path = Path(path)
    report = {"path": str(path), "ok": True, "errors": [], "actions": 0}
    try:
        data = load_pack(path)
    except ActionPackError as exc:
        report["ok"] = False
        report["errors"].append(str(exc))
        return report
    errors = validate_action_pack(data, str(path), categories, profiles)
    report["errors"] = errors
    report["ok"] = not errors
    actions = data.get("actions") if isinstance(data, dict) else data
    if isinstance(actions, list):
        report["actions"] = len(actions)
    return report


def validate_dirs(dirs=None, repo_root=None):
    """Validate every *.json in the given (or default) directories."""
    targets = list(dirs) if dirs is not None else schema_dirs(repo_root)
    reports = []
    for folder in targets:
        folder = Path(folder)
        if not folder.is_dir():
            continue
        for path in sorted(folder.glob("*.json")):
            reports.append(validate_action_file(path))
    return reports


def validate_all_action_packs(reports):
    """Convenience: True when every report passed."""
    return all(report.get("ok") for report in reports)

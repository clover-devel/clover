"""Translation support for wolf-fi-core (gettext domain ``wolf-fi``).

Catalogs live in ``/usr/share/locale/<locale>/LC_MESSAGES/wolf-fi.mo`` (and in
the repository tree during tests). The language comes from ``WOLF_FI_LANG``,
the user's Wolf-Fi language file (``~/.config/wolf-fi/language``) or the usual
POSIX locale variables. English is the neutral default; pt-BR is translated.
"""

import gettext
import os
from pathlib import Path

DOMAIN = "wolf-fi"
SUPPORTED = ("en_US", "pt_BR")


def normalize_language(value):
    raw = (value or "").strip().lower().replace("-", "_")
    if raw.startswith("pt"):
        return "pt_BR"
    if raw.startswith("en") or not raw or raw in ("c", "posix"):
        return "en_US"
    return "en_US"


def current_language(env=None):
    env = os.environ if env is None else env
    for key in ("WOLF_FI_LANG", "LANGUAGE", "LC_ALL", "LC_MESSAGES", "LANG"):
        value = env.get(key, "")
        if value:
            return normalize_language(value.split(":")[0])
    cfg = Path(env.get("XDG_CONFIG_HOME", os.path.expanduser("~/.config"))) / "wolf-fi" / "language"
    try:
        if cfg.is_file():
            return normalize_language(cfg.read_text(encoding="utf-8").strip())
    except OSError:
        pass
    return "en_US"


def locale_roots():
    roots = []
    here = Path(__file__).resolve()
    for parent in here.parents:
        for rel in (Path("packaging/wolf-fi-core/usr/share/locale"),
                    Path("usr/share/locale")):
            cand = parent / rel
            if cand.is_dir() and cand not in roots:
                roots.append(cand)
    installed = Path("/usr/share/locale")
    if installed.is_dir() and installed not in roots:
        roots.append(installed)
    return roots


def _catalog():
    lang = current_language()
    for root in locale_roots():
        try:
            return gettext.translation(DOMAIN, localedir=str(root), languages=[lang], fallback=False)
        except OSError:
            continue
    return gettext.NullTranslations()


def _(message):
    """Translate one message id; returns the original text as fallback."""
    try:
        return _catalog().gettext(message)
    except Exception:
        return message


def ngettext(singular, plural, count):
    try:
        return _catalog().ngettext(singular, plural, count)
    except Exception:
        return singular if count == 1 else plural

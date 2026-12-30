#!/usr/bin/env bash
# Wolf-Fi OS - check-release.sh
# ---------------------------------------------------------------------------
# Read-only check of the mechanical release state (for example before 27.01.0).
# It does not change files. It checks:
#   - VERSION (current, series and next version)
#   - Version: in all packaging/*/DEBIAN/control
#   - APP_VERSION in every tool
#   - os-release, lsb-release, issue, motd and Calamares branding
#   - site pages and docs/README.md with the current version
#   - no __pycache__ / *.pyc in packaging
# Usage: scripts/check-release.sh [--help]
# Exit code 0 when every check passes, 1 otherwise.
# ---------------------------------------------------------------------------
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_ROOT"

case "${1:-}" in
    -h|--help) sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    "") ;;
    *) echo "Unknown argument: $1" >&2; exit 2 ;;
esac

OK=0
FAIL=0
ok()   { OK=$((OK + 1)); printf '  [ OK ]    %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf '  [ FAIL ]  %s\n' "$*"; }

ver() { sed -n 's/^WOLF_FI_VERSION="\(.*\)"$/\1/p' VERSION | head -n 1; }
ser() { sed -n 's/^WOLF_FI_SERIES="\(.*\)"$/\1/p' VERSION | head -n 1; }
nxt() { sed -n 's/^WOLF_FI_NEXT_VERSION="\(.*\)"$/\1/p' VERSION | head -n 1; }

CUR="$(ver)"; SERIES="$(ser)"; NEXT="$(nxt)"
[ -n "$CUR" ] && ok "VERSION current: $CUR" || fail "VERSION current missing"
[[ "$CUR" =~ ^[0-9]{2}\.[0-9]{2}\.[0-9]+(~alfa)?$ ]] && ok "VERSION format: AA.MM.x (or ~alfa)" || fail "VERSION format invalid: $CUR"
[ "$SERIES" = "${CUR%.*}" ] && ok "VERSION series: $SERIES" || fail "WOLF_FI_SERIES ($SERIES) is not the series of $CUR"
[ -n "$NEXT" ] && ok "VERSION next series: $NEXT" || fail "WOLF_FI_NEXT_VERSION missing"

bad=0
for ctl in packaging/*/DEBIAN/control; do
    grep -q "^Version: $CUR$" "$ctl" || { fail "$ctl: Version is not $CUR"; bad=1; }
done
[ "$bad" -eq 0 ] && ok "all packaging/*/DEBIAN/control use Version: $CUR"

bad=0
while IFS= read -r line; do
    f="${line%%:*}"; v="${line##*APP_VERSION*=}"; v="$(printf '%s' "$v" | tr -d ' \"')"
    case "$v" in
        ""|core.*) continue ;;
    esac
    [ "$v" = "$CUR" ] || { fail "$f: APP_VERSION is $v"; bad=1; }
done < <(grep -rn 'APP_VERSION *= *"' packaging --include='*' 2>/dev/null | grep -v '__pycache__')
[ "$bad" -eq 0 ] && ok "all APP_VERSION values are $CUR"

for f in packaging/wolf-fi-base-config/etc/os-release packaging/wolf-fi-base-config/usr/lib/os-release; do
    grep -qx "WOLF_FI_VERSION=\"$CUR\"" "$f" && grep -qx "WOLF_FI_NEXT_VERSION=\"$NEXT\"" "$f" \
        && ok "$f: current and next version" || fail "$f: version mismatch"
done
cmp -s packaging/wolf-fi-base-config/etc/os-release packaging/wolf-fi-base-config/usr/lib/os-release \
    && ok "os-release copies are identical" || fail "etc/os-release and usr/lib/os-release differ"

grep -q "Wolf-Fi OS $SERIES" packaging/wolf-fi-base-config/etc/motd \
    && ok "motd shows Wolf-Fi OS $SERIES" || fail "motd does not show Wolf-Fi OS $SERIES"
grep -q "Wolf-Fi OS $SERIES" packaging/wolf-fi-base-config/etc/issue \
    && ok "issue shows Wolf-Fi OS $SERIES" || fail "issue does not show Wolf-Fi OS $SERIES"

grep -qE "^    version:[[:space:]]+$CUR$" packaging/wolf-fi-calamares/etc/calamares/branding/wolf-fi/branding.desc \
    && ok "Calamares branding version: $CUR" || fail "Calamares branding version is not $CUR"

for f in site/index.html site/en/index.html; do
    [ -f "$f" ] && grep -q "$CUR" "$f" && ok "$f mentions $CUR" || fail "$f does not mention $CUR"
done
grep -q "$CUR" docs/README.md && ok "docs/README.md mentions $CUR" || fail "docs/README.md does not mention $CUR"

if find packaging -type d -name '__pycache__' | grep -q . || find packaging -type f -name '*.pyc' | grep -q .; then
    fail "packaging has __pycache__ or *.pyc files (remove them before release)"
else
    ok "packaging has no __pycache__ or *.pyc files"
fi

echo
echo "Wolf-Fi check-release - OK: $OK | FAIL: $FAIL"
[ "$FAIL" -eq 0 ]

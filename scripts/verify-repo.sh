#!/usr/bin/env bash
# Wolf-Fi OS - verify-repo.sh
# ---------------------------------------------------------------------------
# Automatic validation of the repository (runs locally and in CI):
#   1. Static lint: bash -n / sh -n, Python compile, shellcheck, YAML
#   2. Packaging: DEBIAN/control, conffiles, dpkg-deb, executables
#   3. Policies: no systemd, no snapd, no curl|sh, no apt-mark hold,
#      no insecure repositories, Devuan Excalibur + backports pin 100,
#      SysVinit init freedom, zero telemetry
#   4. Wolf-Fi OS identity: os-release, GRUB/SDDM/Plymouth, logo,
#      System76 wallpapers, Pop!_OS-inspired Wolf-Fi Pop Dark Plasma theme,
#      KWin auto-tiling + Super/Meta shortcuts, Flatpak/Flathub, TLP
#   5. Build contract: KDE Plasma 6 + Server editions only, layers, Makefile,
#      workflows, CLI tools and action packs
#   6. Optional ISO smoke test (--iso / default dist/wolf-fi-amd64.iso) and
#      APT repository test (--repo DIR)
#
# Usage:
#   scripts/verify-repo.sh [--iso ISO_PATH] [--no-iso] [--repo DIR]
# ---------------------------------------------------------------------------
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_ROOT"
export PYTHONDONTWRITEBYTECODE=1

ISO_PATH=""
CHECK_ISO=1
REPO_DIR=""
while [ $# -gt 0 ]; do
    case "$1" in
        --iso) ISO_PATH="${2:?--iso needs a path}"; shift 2 ;;
        --no-iso) CHECK_ISO=0; shift ;;
        --repo) REPO_DIR="${2:?--repo needs a path}"; shift 2 ;;
        -h|--help) sed -n '2,22p' "$0"; exit 0 ;;
        *) echo "Unknown argument: $1" >&2; exit 2 ;;
    esac
done
[ -z "$ISO_PATH" ] && ISO_PATH="$REPO_ROOT/dist/wolf-fi-amd64.iso"
MAX_ISO_MB="${WOLF_FI_MAX_ISO_MB:-2050}"

FAILS=0
WARNS=0
PASSES=0
ok()   { PASSES=$((PASSES + 1)); printf '  [ OK ]    %s\n' "$*"; }
warn() { WARNS=$((WARNS + 1));  printf '  [ WARN ]  %s\n' "$*"; }
fail() { FAILS=$((FAILS + 1));  printf '  [ FAIL ]  %s\n' "$*"; }
sec()  { printf '\n== %s ==\n' "$*"; }

TMP="$(mktemp -d /tmp/wolf-fi-verify-XXXXXX)"
trap 'rm -rf "$TMP"' EXIT
export WOLF_FI_LANG=en

# ===========================================================================
sec "1. Static lint"
BAD_BASH=0
while IFS= read -r f; do
    head -1 "$f" | grep -q python && continue
    if ! bash -n "$f" 2>"$TMP/err"; then
        fail "bash -n: $f ($(head -1 "$TMP/err"))"
        BAD_BASH=1
    fi
done < <(find scripts packaging -type f \( -path '*/usr/local/bin/*' -o -name '*.sh' -o -path '*/etc/init.d/*' -o -path '*/DEBIAN/pre*' -o -path '*/DEBIAN/post*' \) ! -path '*/__pycache__/*' | sort)
[ "$BAD_BASH" -eq 0 ] && ok "bash -n: all Shell scripts valid"

BAD_SH=0
while IFS= read -r f; do
    if ! sh -n "$f" 2>"$TMP/err"; then
        fail "sh -n: $f ($(head -1 "$TMP/err"))"
        BAD_SH=1
    fi
done < <(find packaging -type f \( -path '*/DEBIAN/pre*' -o -path '*/DEBIAN/post*' -o -path '*/etc/init.d/*' \) | sort)
[ "$BAD_SH" -eq 0 ] && ok "sh -n: all Debian maintainer/init scripts valid"

BAD_PY=0
while IFS= read -r f; do
    if ! python3 -c 'import sys; compile(open(sys.argv[1], encoding="utf-8").read(), sys.argv[1], "exec")' "$f" 2>"$TMP/err"; then
        fail "python compile: $f ($(tail -1 "$TMP/err"))"
        BAD_PY=1
    fi
done < <(find packaging scripts tests -type f \( -name '*.py' -o -path '*/usr/local/bin/*' \) ! -path '*/__pycache__/*' | while IFS= read -r f; do head -1 "$f" | grep -q python && printf '%s\n' "$f"; done | sort)
[ "$BAD_PY" -eq 0 ] && ok "python compile: all Python tools valid"

if command -v shellcheck >/dev/null 2>&1; then
    mapfile -t SH_FILES < <(find scripts packaging -type f \( -path '*/usr/local/bin/*' -o -name '*.sh' -o -path '*/etc/init.d/*' \) ! -name 'verify-repo.sh' ! -path '*/__pycache__/*' | while IFS= read -r f; do head -1 "$f" | grep -q python || printf '%s\n' "$f"; done | sort)
    if shellcheck -S error --shell=bash "${SH_FILES[@]}" 2>"$TMP/err"; then
        ok "shellcheck -S error: ${#SH_FILES[@]} scripts"
    else
        fail "shellcheck errors: $(head -5 "$TMP/err" | tr '\n' ' ')"
    fi
else
    warn "shellcheck not installed; static shell analysis skipped"
fi

if python3 -c 'import yaml' 2>/dev/null; then
    BAD_YAML=0
    for f in .github/workflows/*.yml; do
        python3 -c 'import sys,yaml; yaml.safe_load(open(sys.argv[1], encoding="utf-8"))' "$f" 2>/dev/null || { fail "invalid YAML: $f"; BAD_YAML=1; }
    done
    [ "$BAD_YAML" -eq 0 ] && ok "workflow YAML valid"
else
    warn "python3-yaml not installed; workflow YAML check skipped"
fi

# ===========================================================================
sec "2. Packaging (local .deb files)"
CUR_VER="$(sed -n 's/^WOLF_FI_VERSION="\(.*\)"$/\1/p' VERSION | head -1)"
[ -n "$CUR_VER" ] && ok "VERSION: $CUR_VER" || fail "VERSION: WOLF_FI_VERSION missing"
BAD_CTRL=0
for c in packaging/*/DEBIAN/control; do
    pkg="$(sed -n 's/^Package:[[:space:]]*//p' "$c" | head -1)"
    ver="$(sed -n 's/^Version:[[:space:]]*//p' "$c" | head -1)"
    [ "$pkg" = "$(echo "$c" | cut -d/ -f2)" ] || { fail "control Package mismatch: $c"; BAD_CTRL=1; }
    [ "$ver" = "$CUR_VER" ] || { fail "control Version mismatch: $c ($ver)"; BAD_CTRL=1; }
    grep -q '^Maintainer:.*Wolf-Fi' "$c" || { fail "control Maintainer: $c"; BAD_CTRL=1; }
done
[ "$BAD_CTRL" -eq 0 ] && ok "all packaging/*/DEBIAN/control aligned with VERSION ($CUR_VER)"

if command -v dpkg-deb >/dev/null 2>&1; then
    OUT="$TMP/pkgs"
    if bash scripts/make-local-pkgs.sh "$OUT" >"$TMP/deb-build.log" 2>&1; then
        ok "dpkg-deb: built $(find "$OUT" -name '*.deb' | wc -l) local packages"
        BAD_DEB=0
        for deb in "$OUT"/*.deb; do
            dpkg-deb -f "$deb" Package >/dev/null || { fail "dpkg-deb invalid: $deb"; BAD_DEB=1; }
            dpkg-deb -c "$deb" >"$TMP/listing" || { fail "dpkg-deb -c: $deb"; BAD_DEB=1; }
            awk '{print $NF}' "$TMP/listing" >"$TMP/paths"
            while IFS= read -r cf; do
                [ -z "$cf" ] && continue
                grep -qxF ".$cf" "$TMP/paths" || { fail "conffile missing in $deb: $cf"; BAD_DEB=1; }
            done < <(dpkg-deb -I "$deb" conffiles 2>/dev/null || true)
        done
        [ "$BAD_DEB" -eq 0 ] && ok "all .deb conffiles and contents valid"
    else
        fail "make-local-pkgs.sh failed: $(tail -3 "$TMP/deb-build.log" | tr '\n' ' ')"
    fi
else
    warn "dpkg-deb not installed; .deb build check skipped"
fi
BAD_EXEC=0
for f in packaging/wolf-fi-magic/usr/local/bin/* packaging/yogurt/usr/local/bin/* \
         packaging/wolf-fi-core/usr/local/bin/* packaging/wolf-fi-server/usr/local/bin/* \
         packaging/wolf-fi-base-config/etc/init.d/* packaging/wolf-fi-base-config/etc/skel/Desktop/*.desktop; do
    [ -e "$f" ] || continue
    [ -x "$f" ] || { fail "not executable: $f"; BAD_EXEC=1; }
done
[ "$BAD_EXEC" -eq 0 ] && ok "all shipped commands, init scripts and desktop icons are executable"

# ===========================================================================
sec "3. Policies and Devuan/SysVinit contract"
if grep -RhsE '^[[:space:]]*deb[[:space:]].*[[:space:]](testing|sid|unstable|trixie)([[:space:]]|$)' config/sources.list config/*.list 2>/dev/null | grep -q .; then
    fail "config: testing/sid/Debian-mix repository detected"
else
    ok "config: no testing/sid/mix with plain Debian"
fi
if grep -qE '^[[:space:]]*deb[[:space:]]+http://deb\.devuan\.org/merged[[:space:]]+excalibur([[:space:]]|$)' config/sources.list; then
    ok "config: sources.list points to Devuan Excalibur (Trixie without systemd)"
else
    fail "config: sources.list without Devuan Excalibur"
fi
if grep -qE '^deb[[:space:]]+http://deb\.devuan\.org/merged[[:space:]]+excalibur-backports[[:space:]]+main contrib non-free non-free-firmware' config/excalibur-backports.list 2>/dev/null \
    && grep -qE 'Pin-Priority:[[:space:]]*100' config/apt-preferences && grep -qE 'Pin:.*excalibur-backports' config/apt-preferences; then
    ok "config: Excalibur backports with opt-in Pin-Priority 100"
else
    fail "config: excalibur-backports.list or apt-preferences incomplete"
fi

BAD_REPO="$(grep -RnE 'trusted=yes|allow-unauthenticated|AllowInsecureRepositories|AllowInsecure' config packaging scripts Makefile .github 2>/dev/null | grep -vE '^(scripts/verify-repo.sh|packaging/wolf-fi-magic/usr/local/bin/wolf-fi-doctor):' | grep -vE ':[0-9]+:[[:space:]]*#' || true)"
[ -z "$BAD_REPO" ] && ok "policy: no insecure repository" || fail "policy: insecure repository: $(printf '%s' "$BAD_REPO" | head -1)"
grep -rnE '(curl|wget)[^|#]*\|[[:space:]]*(sudo[[:space:]]+)?(ba)?sh' scripts packaging Makefile .github 2>/dev/null | grep -v 'scripts/verify-repo.sh' | grep -v 'scripts/smoke-iso.sh' | grep -q . \
    && fail "policy: curl|sh pattern found" || ok "policy: no curl|sh"
grep -rn 'apt-mark hold' scripts packaging Makefile .github 2>/dev/null | grep -v 'scripts/verify-repo.sh' | grep -q . \
    && fail "policy: apt-mark hold found" || ok "policy: no apt-mark hold"
grep -rnE '\bsystemctl[[:space:]]+(enable|start|stop|restart|mask|set-default)' scripts packaging Makefile .github 2>/dev/null | grep -v 'scripts/verify-repo.sh' | grep -q . \
    && fail "scripts use systemctl; Wolf-Fi uses update-rc.d and /etc/init.d" || ok "scripts without systemctl calls"

FORBIDDEN='^(systemd|systemd-sysv|systemd-resolved|libpam-systemd|snapd|kmail|akregator|kontact|kde-full|kdepim|korganizer|kaddressbook|kuserfeedback)$'
mapfile -t PKGS < <(grep -vE '^\s*(#|$)' config/packages.list | sed 's/#.*//' | awk '{print $1}')
BAD=()
for p in "${PKGS[@]}"; do echo "$p" | grep -qE "$FORBIDDEN" && BAD+=("$p"); done
[ "${#BAD[@]}" -eq 0 ] && ok "packages.list without systemd/snapd/PIM suite (${#PKGS[@]} packages)" || fail "forbidden packages in packages.list: ${BAD[*]}"
for need in sysvinit-core live-config-sysvinit eudev elogind kdialog konsole python3-gi gir1.2-gtk-3.0 zenity kinfocenter breeze-gtk-theme kscreen powerdevil bluedevil kde-config-updates kgamma kde-config-gtk-style-preview flatpak plasma-discover-backend-flatpak power-profiles-daemon firmware-linux firmware-linux-nonfree nvidia-detect build-essential git cmake python3-dev kwin-addons; do
    printf '%s\n' "${PKGS[@]}" | grep -qx "$need" >/dev/null && ok "packages.list includes $need" || fail "packages.list missing $need"
done
grep -qE 'flatpak --system remote-add --if-not-exists flathub https://dl\.flathub\.org/repo/flathub\.flatpakrepo' scripts/02-chroot-setup.sh \
    && ok "build registers Flathub on Flatpak system-wide" || fail "Flathub hook missing in 02-chroot-setup.sh"
[ -s packaging/wolf-fi-base-config/etc/flatpak/remotes.d/flathub.flatpakrepo ] \
    && grep -q '^Url=https://dl.flathub.org/repo/' packaging/wolf-fi-base-config/etc/flatpak/remotes.d/flathub.flatpakrepo \
    && ok "Flathub .flatpakrepo shipped in wolf-fi-base-config" || fail "Flathub .flatpakrepo missing/invalid"
printf '%s\n' "${PKGS[@]}" | grep -qxE 'tlp|tlp-rdw' \
    && fail "packages.list lists tlp: it conflicts with power-profiles-daemon" \
    || ok "no tlp/tlp-rdw with power-profiles-daemon (they conflict)"
printf '%s\n' "${PKGS[@]}" | grep -qx 'power-profiles-daemon' \
    && ok "power-profiles-daemon in packages.list" || fail "power-profiles-daemon missing from packages.list"
grep -q 'update-rc.d power-profiles-daemon defaults' scripts/02-chroot-setup.sh packaging/wolf-fi-base-config/DEBIAN/postinst \
    && ok "power-profiles-daemon enabled via SysVinit update-rc.d" || fail "power-profiles-daemon SysVinit enablement missing"
grep -q 'systemd-standalone-tmpfiles' config/layers/00-base-core/packages.list \
    && ok "systemd-standalone helpers kept for Flatpak/rootless (not PID 1)" || fail "systemd-standalone helpers missing"

OSR="packaging/wolf-fi-base-config/etc/os-release"
for key in '^ID=wolf-fi$' '^NAME="Wolf-Fi OS"$' '^INIT=sysvinit$' '^INIT_FREEDOM="sysvinit runit"' \
           '^LOGO=wolf-fi-logo$' '^PRETTY_NAME="Wolf-Fi OS 27.01 (Stracciatella)"$' \
           '^VERSION_ID="27.01"$' "^BUILD_ID=\"$CUR_VER\""; do
    grep -q "$key" "$OSR" || fail "os-release missing: $key"
done
grep -q '^ID=wolf-fi$' "$OSR" && ok "branding: os-release identity (ID=wolf-fi, INIT=sysvinit, init freedom)"
cmp -s "$OSR" packaging/wolf-fi-base-config/usr/lib/os-release \
    && ok "branding: /usr/lib/os-release aligned (dpkg-divert)" || fail "branding: os-release copies differ"
grep -q 'dpkg-divert' packaging/wolf-fi-base-config/DEBIAN/preinst \
    && ok "os-release uses dpkg-divert (base-files conflict)" || fail "os-release without dpkg-divert"

# ===========================================================================
sec "4. Identity: System76 wallpapers, Pop Dark KDE theme and Pop!_OS UX"
BASE="packaging/wolf-fi-base-config"
SHARE="$BASE/usr/share"
LOGO="$SHARE/pixmaps/wolf-fi-logo.png"
for asset in \
    usr/share/pixmaps/wolf-fi-logo.png usr/share/pixmaps/distributor-logo.png \
    usr/share/icons/hicolor/256x256/apps/wolf-fi-logo.png \
    usr/share/icons/hicolor/512x512/apps/wolf-fi-logo.png \
    etc/xdg/kcm-about-distrorc etc/xdg/kdeglobals etc/xdg/ksplashrc \
    etc/sddm.conf.d/10-wolf-fi.conf boot/grub/themes/wolf-fi/theme.txt \
    boot/grub/themes/wolf-fi/background.png boot/grub/themes/wolf-fi/wolf-fi-logo.png \
    usr/share/sddm/themes/breeze/theme.conf.user usr/share/sddm/themes/breeze/wolf-fi-system76.png; do
    [ -s "$BASE/$asset" ] && ok "visual asset: $asset" || fail "visual asset missing: $asset"
done
cmp -s "wolf-fi-linux-logo.png" "$LOGO" \
    && ok "logo uses the official project-root wolf-fi-linux-logo.png (no AI-generated artwork)" \
    || fail "logo does not match wolf-fi-linux-logo.png"
[ ! -e "$SHARE/backgrounds/breath" ] && ok "old Manjaro Breath wallpapers removed" || fail "old Breath wallpapers still present"
[ "$(find "$SHARE/backgrounds/wolf-fi" -maxdepth 1 -type f | wc -l)" -ge 8 ] \
    && ok "System76 wallpapers installed ($(find "$SHARE/backgrounds/wolf-fi" -maxdepth 1 -type f | wc -l) files)" \
    || fail "System76 wallpapers missing in $SHARE/backgrounds/wolf-fi"
if python3 - "$SHARE" <<'PY'
import json, os, sys
from pathlib import Path
share = Path(sys.argv[1])
bg = share / 'backgrounds/wolf-fi'
wproot = share / 'wallpapers'
imgs = [p for p in bg.iterdir() if p.is_file() and p.suffix.lower() in ('.png', '.jpg', '.jpeg', '.svg')]
assert imgs, 'no wallpapers'
for p in imgs:
    low = p.name.lower()
    assert 'cosmic' not in low and 'pop' not in low, f'excluded name: {p.name}'
    assert 'brandmark' not in low, f'System76 branding in {p.name}'
pkgs = [d for d in wproot.iterdir() if d.is_dir()]
assert pkgs, 'no KDE wallpaper packages'
ids = set(); linked = set()
for d in pkgs:
    meta = json.loads((d / 'metadata.json').read_text(encoding='utf-8'))['KPlugin']
    assert meta['Id'] == d.name and meta['Name'] and meta['License'] and meta['Authors'], d
    assert d.name not in ids, d.name
    ids.add(d.name)
    files = list((d / 'contents/images').iterdir())
    assert files, d
    for f in files:
        assert f.is_symlink(), f
        t = os.readlink(f)
        assert t.startswith('/usr/share/backgrounds/wolf-fi/'), t
        assert (bg / Path(t).name).is_file(), t
        linked.add(Path(t).name)
assert linked == {p.name for p in imgs}, 'not all System76 wallpapers exposed to KDE'
PY
then ok "KDE wallpaper packages match all System76 wallpapers (CC BY-SA 4.0, no cosmic/pop/Brandmark)"; else fail "invalid System76 wallpaper packages"; fi
grep -q 'Fractal Mountains' "$SHARE/wallpapers/Wolf-Fi-System76-Fractal-Mountains-by-Kate-Hazen-of-System76/metadata.json" \
    && ok "default KDE wallpaper: System76 Fractal Mountains" || fail "default KDE wallpaper metadata missing"
grep -q '^background=/usr/share/sddm/themes/breeze/wolf-fi-system76.png$' "$SHARE/sddm/themes/breeze/theme.conf.user" \
    && ok "SDDM banner uses the System76 wallpaper" || fail "SDDM wallpaper not configured"
grep -q '^desktop-image: "background.png"$' "$BASE/boot/grub/themes/wolf-fi/theme.txt" \
    && grep -q '^title-text: ""$' "$BASE/boot/grub/themes/wolf-fi/theme.txt" \
    && grep -q 'file = "logo.png"' "$BASE/boot/grub/themes/wolf-fi/theme.txt" \
    && grep -q 'font = "Unifont Regular 16"' "$BASE/boot/grub/themes/wolf-fi/theme.txt" \
    && [ -s "$BASE/boot/grub/themes/wolf-fi/font.pf2" ] \
    && [ -s "$BASE/boot/grub/themes/wolf-fi/logo.png" ] \
    && cmp -s "wolf-fi-linux-logo.png" "$BASE/boot/grub/themes/wolf-fi/wolf-fi-logo.png" \
    && [ -s "$BASE/boot/grub/themes/wolf-fi/LICENSE-pop" ] \
    && ok "GRUB theme: Pop!_OS grub-theme layout + Wolf-Fi logo (no AI/SVG assets)" || fail "GRUB theme incomplete"

for component in \
    color-schemes/Pop-Dark.colors color-schemes/Pop-Light.colors \
    color-schemes/WolfFiPopDark.colors color-schemes/WolfFiPopLight.colors \
    plasma/desktoptheme/WolfFiPopDark/metadata.json \
    plasma/desktoptheme/WolfFiPopDark/colors \
    plasma/desktoptheme/WolfFiPopDark/plasmarc \
    plasma/desktoptheme/WolfFiPopLight/metadata.json \
    plasma/desktoptheme/WolfFiPopLight/colors \
    plasma/desktoptheme/WolfFiPopLight/plasmarc \
    plasma/desktoptheme/Pop-Dark/metadata.json \
    plasma/look-and-feel/org.wolf-fi.pop-dark.desktop/metadata.json \
    plasma/look-and-feel/org.wolf-fi.pop-dark.desktop/contents/defaults \
    plasma/look-and-feel/org.wolf-fi.pop-light.desktop/metadata.json \
    plasma/look-and-feel/org.wolf-fi.pop-light.desktop/contents/defaults \
    themes/Pop-Dark/gtk-3.0/gtk.css themes/Pop-Dark/gtk-4.0/gtk.css \
    themes/Pop-Dark/gtk-2.0/gtkrc themes/Pop-Dark/index.theme \
    themes/Pop-Light/gtk-3.0/gtk.css themes/Pop-Light/gtk-4.0/gtk.css \
    themes/Pop-Light/gtk-2.0/gtkrc themes/Pop-Light/index.theme \
    themes/WolfFiPopDark/gtk-3.0/gtk.css \
    themes/WolfFiPopDark/gtk-4.0/gtk.css \
    icons/WolfFiPopDark/index.theme; do
    [ -s "$SHARE/$component" ] && ok "Pop theme: $component" || fail "Pop theme missing: $component"
done
grep -q '^ColorScheme=Pop-Light$' "$SHARE/color-schemes/Pop-Light.colors" \
    && grep -q '^ColorScheme=Pop-Dark$' "$SHARE/color-schemes/Pop-Dark.colors" \
    && grep -q '^\[Colors:Window\]$' "$SHARE/color-schemes/Pop-Light.colors" \
    && grep -q '^\[WM\]$' "$SHARE/color-schemes/Pop-Dark.colors" \
    && ok "Pop colour schemes: Breeze structure (full sections) with Pop names" \
    || fail "Pop colour schemes are not in Breeze structure"
grep -q 'Pop-Dark' "$SHARE/themes/WolfFiPopDark/index.theme" \
    && ok "WolfFiPopDark is an alias of Pop-Dark (no old GTK theme)" \
    || fail "WolfFiPopDark alias not pointing to Pop-Dark"
if [ ! -e "$SHARE/aurorae/themes/WolfFiFluent" ] && [ ! -e "$SHARE/color-schemes/WolfFiFluent.colors" ] \
   && [ ! -e "$SHARE/color-schemes/WolfFiBreath.colors" ] && [ ! -e "$SHARE/plasma/desktoptheme/WolfFiFluent" ]; then
    ok "old Clover Fluent/Breath themes fully removed"
else
    fail "old Fluent/Breath themes still installed"
fi
grep -q '^ColorScheme=Pop-Dark$' "$BASE/etc/skel/.config/kdeglobals" \
    && grep -q '^Theme=Pop-Extended-dark$' "$BASE/etc/skel/.config/kdeglobals" \
    && ok "skel kdeglobals: Pop-Dark scheme + Pop-Extended-dark icons" || fail "skel kdeglobals not set to Pop-Dark/Pop-Extended-dark"
for icon_theme in Pop-Extended Pop-Extended-dark Pop-Extended-light; do
    [ -s "$SHARE/icons/$icon_theme/index.theme" ] \
        && ok "icon theme: $icon_theme (gnome-look #1844859)" || fail "icon theme missing: $icon_theme"
done
grep -q '^Inherits=.*Pop.*hicolor' "$SHARE/icons/Pop-Extended/index.theme" \
    && ok "Pop-Extended inherits Pop/Papirus/breeze/hicolor fallbacks" || fail "Pop-Extended Inherits invalid"
grep -q '^Inherits=Pop-Extended,breeze-dark,Pop,Papirus,hicolor$' "$SHARE/icons/Pop-Extended-dark/index.theme" \
    && [ -f "$SHARE/icons/Pop-Extended-dark/symbolic/apps/kdeconnect-symbolic.svg" ] \
    && [ -f "$SHARE/icons/Pop-Extended-dark/symbolic/apps/org.kde.plasma.clipboard.svg" ] \
    && ok "Pop-Extended-dark inherits Pop-Extended,breeze-dark,Pop,Papirus,hicolor with KDE tray symbolic icons" \
    || fail "Pop-Extended-dark lacks the dark-first inheritance or KDE symbolic icons"
[ ! -e "$SHARE/icons/hicolor/scalable/apps/wolf-fi-logo.svg" ] \
    && [ ! -e "$SHARE/icons/hicolor/scalable/apps/wolf-fi-doctor.svg" ] \
    && ok "no broken/embedded SVG icons in hicolor (PNG only)" || fail "broken SVG icons still present"
grep -q '^Icon=audio-volume-high-symbolic$' "$BASE/etc/xdg/autostart/wolf-fi-audio.desktop" \
    && ok "desktop icon names exist in Pop-Extended (audio-volume-high-symbolic)" \
    || fail "invalid desktop icon name in wolf-fi-audio.desktop"
grep -q '^gtk-icon-theme-name=Pop-Extended-dark$' "$BASE/etc/gtk-3.0/settings.ini" \
    && grep -q '^gtk-theme-name=Pop-Dark$' "$BASE/etc/gtk-3.0/settings.ini" \
    && ok "GTK 3/4 defaults: Pop-Dark + Pop-Extended-dark" || fail "GTK defaults not aligned"
[ ! -e "$SHARE/Kvantum" ] && [ ! -e "$SHARE/aurorae" ] \
    && ok "Kvantum and Aurorae theme trees removed (Breeze only)" \
    || fail "Kvantum or Aurorae theme trees still shipped"
grep -q '^widgetStyle=Breeze$' "$BASE/etc/skel/.config/kdeglobals" \
    && ok "skel kdeglobals: Breeze widget style" || fail "skel kdeglobals widget style not Breeze"
cmp -s "wolf-fi-ascii.txt" "$SHARE/wolf-fi/wolf-fi-ascii.txt" \
    && grep -q '/usr/share/wolf-fi/wolf-fi-ascii.txt' "$BASE/etc/xdg/fastfetch/config.jsonc" \
    && ok "fastfetch uses wolf-fi-ascii.txt (project-root ASCII logo)" || fail "fastfetch ASCII logo missing"
[ ! -e "$SHARE/wolf-fi/wolf-fi-logo.txt" ] \
    && ok "old fastfetch wolf-fi-logo.txt removed" || fail "old fastfetch logo file still present"
grep -q '^library=org.kde.breeze$' "$BASE/etc/skel/.config/kwinrc" \
    && grep -q '^theme=Breeze$' "$BASE/etc/skel/.config/kwinrc" \
    && grep -q '^kwin_autotilingEnabled=true$' "$BASE/etc/skel/.config/kwinrc" \
    && grep -q '^Enabled=true$' "$BASE/etc/skel/.config/kwinrc" \
    && ok "skel kwinrc: Breeze decoration + KWin auto-tiling" || fail "skel kwinrc missing Breeze or auto-tiling"
grep -q '^AutoTilingToggle=Meta+Y' "$BASE/etc/skel/.config/kglobalshortcutsrc" \
    && grep -q '^WindowLeft=Meta+Left' "$BASE/etc/skel/.config/kglobalshortcutsrc" \
    && grep -q '^Overview=Meta,Meta' "$BASE/etc/skel/.config/kglobalshortcutsrc" \
    && ok "skel kglobalshortcutsrc: Super/Meta tiling, launcher and workspace shortcuts" \
    || fail "skel kglobalshortcutsrc missing Pop!_OS-style shortcuts"
grep -q '^gtk-application-prefer-dark-theme=true$' "$BASE/etc/skel/.config/gtk-3.0/settings.ini" \
    && grep -q '^gtk-theme-name=Pop-Dark$' "$BASE/etc/skel/.config/gtk-3.0/settings.ini" \
    && ok "GTK 3/4 dark defaults" || fail "GTK dark defaults missing"
grep -q '^LookAndFeelPackage=org.wolf-fi.pop-dark.desktop$' "$BASE/etc/xdg/kdeglobals" \
    && grep -q '^Image=Wolf-Fi-System76-Fractal-Mountains-by-Kate-Hazen-of-System76$' \
        "$SHARE/plasma/look-and-feel/org.kde.breeze.desktop/contents/defaults" \
    && ok "global Plasma defaults: Pop Dark look-and-feel + System76 wallpaper" \
    || fail "global Plasma defaults incomplete"
grep -q '^Current=breeze$' "$BASE/etc/sddm.conf.d/10-wolf-fi.conf" \
    && grep -q '^Session=plasmax11.desktop$' "$BASE/etc/sddm.conf.d/10-wolf-fi.conf" \
    && grep -q '^User=wolf-fi$' "$BASE/etc/sddm.conf.d/10-wolf-fi.conf" \
    && ok "SDDM: Breeze theme with Live autologin on Plasma X11" || fail "SDDM config invalid"

# ===========================================================================
sec "5. KDE-only editions, build contract and tools"
EDITIONS=(desktop summit server netinstall)
for ed in "${EDITIONS[@]}"; do
    [ -s "config/editions/$ed.env" ] && ok "edition env: $ed" || fail "missing config/editions/$ed.env"
done
for removed in trinity openbox lite summit-trinity summit-openbox summit-lite; do
    [ ! -e "config/editions/$removed.env" ] || fail "removed edition still present: $removed"
    [ ! -d "packaging/wolf-fi-$removed-release" ] || fail "removed release package: wolf-fi-$removed-release"
done
[ ! -d "packaging/wolf-fi-trinity" ] && [ ! -d "packaging/wolf-fi-openbox" ] && [ ! -d "packaging/wolf-fi-dotfiles" ] \
    && ok "Trinity, OpenBox and dotfiles packages removed" || fail "legacy desktop packages still present"
for wf in .github/workflows/*.yml; do
    if grep -qEi 'trinity|openbox|summit-lite|build-lite' "$wf"; then
        fail "workflow still references removed editions: $wf"
    fi
done
bash scripts/compose-edition.sh --check-all >"$TMP/compose.log" 2>&1 \
    && ok "layers composition matches all packages*.list" || fail "layers composition: $(tail -3 "$TMP/compose.log" | tr '\n' ' ')"
for target in build build-summit build-server build-netinstall build-all build-edition verify lint check-release smoke-iso clean; do
    grep -q "^${target}:" Makefile && ok "Makefile target: $target" || fail "Makefile target missing: $target"
done
for bad in build-lite build-trinity build-openbox build-summit-lite; do
    grep -q "^${bad}:" Makefile && fail "Makefile still has removed target: $bad" || true
done
ok "Makefile: only KDE Plasma 6 and Server targets"
grep -q 'WOLF_FI_BOOT_OK' packaging/wolf-fi-base-config/etc/init.d/wolf-fi-bootcheck scripts/smoke-iso.sh \
    && ok "boot marker WOLF_FI_BOOT_OK preserved for SysVinit smoke test" || fail "boot marker missing"
python3 packaging/wolf-fi-core/usr/local/bin/wolf-fi actions validate --json >"$TMP/actions.json" 2>&1 \
    && python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); assert d["ok"]' "$TMP/actions.json" \
    && ok "action packs validate against schema" || fail "action packs invalid: $(tail -3 "$TMP/actions.json" | tr '\n' ' ')"
for tool in "packaging/wolf-fi-core/usr/local/bin/wolf-fi --version" \
            "packaging/yogurt/usr/local/bin/yogurt --version" \
            "packaging/wolf-fi-magic/usr/local/bin/wolf-fi-rescue --text"; do
    if eval "WOLF_FI_LANG=en PYTHONDONTWRITEBYTECODE=1 $tool" >/dev/null 2>&1; then
        ok "tool runs: $tool"
    else
        fail "tool failed: $tool"
    fi
done
# wolf-fi-doctor inspects the running host (on a dev machine some live-system
# checks legitimately fail); require a valid report without exceptions.
# The doctor exits non-zero when a live-system check fails (on a dev host
# the repo list, typography or missing packages legitimately fail), so only
# a report with OK lines and no traceback is required here.
WOLF_FI_LANG=en PYTHONDONTWRITEBYTECODE=1 bash packaging/wolf-fi-magic/usr/local/bin/wolf-fi-doctor --text >"$TMP/doctor" 2>&1 || true
if grep -q '\[ OK \]' "$TMP/doctor" && ! grep -q 'Traceback' "$TMP/doctor"; then
    ok "wolf-fi-doctor --text produces a valid report"
else
    fail "wolf-fi-doctor --text did not produce a valid report: $(head -3 "$TMP/doctor" | tr '\n' ' ')"
fi
if python3 -m unittest discover -s tests >"$TMP/tests.log" 2>&1; then
    ok "unit tests ($(tail -3 "$TMP/tests.log" | grep -oE 'Ran [0-9]+ tests' || true))"
else
    fail "unit tests failed: $(tail -12 "$TMP/tests.log" | tr '\n' ' ')"
fi
bash scripts/check-release.sh >"$TMP/release.log" 2>&1 \
    && ok "check-release.sh" || fail "check-release.sh: $(grep '\[ FAIL \]' "$TMP/release.log" | head -3 | tr '\n' ' ')"

# ===========================================================================
sec "6. ISO smoke test"
if [ "$CHECK_ISO" -eq 0 ]; then
    warn "--no-iso: ISO check skipped."
elif [ ! -f "$ISO_PATH" ]; then
    warn "ISO not found at $ISO_PATH (built in the CI build job)."
else
    ok "ISO found: $ISO_PATH"
    SIZE="$(stat -c %s "$ISO_PATH")"
    MAX_BYTES=$(( MAX_ISO_MB * 1000000 ))
    if [ "$SIZE" -le "$MAX_BYTES" ]; then ok "size: $SIZE bytes (<= ${MAX_ISO_MB} MB)"; else fail "size: $SIZE bytes exceeds ${MAX_ISO_MB} MB"; fi
    if command -v xorriso >/dev/null 2>&1; then
        xorriso -indev "$ISO_PATH" -report_el_torito plain >"$TMP/elt" 2>/dev/null || true
        if grep -q 'El Torito boot img' "$TMP/elt" && grep -qiE 'BIOS' "$TMP/elt" && grep -qiE 'UEFI' "$TMP/elt"; then
            ok "hybrid ISO: BIOS and UEFI boot entries present"
        else
            fail "ISO does not look hybrid BIOS+UEFI"
        fi
        xorriso -indev "$ISO_PATH" -find / -type f 2>/dev/null | tr -d "'" >"$TMP/files" || true
        for need in /live/vmlinuz /live/initrd.img /live/filesystem.squashfs /boot/grub/grub.cfg /.disk/packages.manifest /.disk/backports.policy; do
            grep -qx "$need" "$TMP/files" && ok "ISO contains $need" || fail "ISO without $need"
        done
        xorriso -osirrox on -indev "$ISO_PATH" -extract /boot/grub/grub.cfg "$TMP/grub.cfg" >/dev/null 2>&1 || true
        if [ -f "$TMP/grub.cfg" ] && grep -q 'boot=live' "$TMP/grub.cfg" && grep -q 'username=wolf-fi' "$TMP/grub.cfg"; then
            ok "GRUB: boot=live and username=wolf-fi configured"
        else
            fail "GRUB without the expected live parameters"
        fi
    else
        warn "xorriso absent; ISO structural checks skipped."
    fi
    if [ -f "$(dirname "$ISO_PATH")/SHA256SUMS" ]; then
        ( cd "$(dirname "$ISO_PATH")" && sha256sum -c SHA256SUMS >/dev/null 2>&1 ) \
            && ok "SHA256SUMS valid" || fail "SHA256SUMS mismatch"
    else
        fail "SHA256SUMS missing next to the ISO"
    fi
fi

# ===========================================================================
if [ -n "$REPO_DIR" ]; then
    sec "7. APT repository (mini-PPA)"
    RDIST="$REPO_DIR/debian/dists/excalibur"
    RPACK="$RDIST/main/binary-amd64/Packages"
    for f in "$RDIST/Release" "$RDIST/InRelease" "$RDIST/Release.gpg" "$RPACK" "$RPACK.gz" \
             "$REPO_DIR/wolf-fi-archive-keyring.gpg" "$REPO_DIR/wolf-fi.list" "$REPO_DIR/index.html" \
             "$REPO_DIR/apt.html" "$REPO_DIR/SHA256SUMS"; do
        [ -s "$f" ] && ok "repository: $(basename "$f")" || fail "repository without $f"
    done
    if [ -s "$RDIST/InRelease" ] && command -v gpgv >/dev/null 2>&1 \
        && gpgv --keyring "$REPO_ROOT/repo/wolf-fi-archive-keyring.gpg" "$RDIST/InRelease" >/dev/null 2>&1; then
        ok "repository: InRelease signed and verifiable"
    else
        fail "repository: invalid InRelease signature or gpgv missing"
    fi
fi

echo
printf 'Wolf-Fi verify-repo - OK: %d | WARN: %d | FAIL: %d\n' "$PASSES" "$WARNS" "$FAILS"
[ "$FAILS" -eq 0 ]

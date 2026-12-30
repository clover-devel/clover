#!/usr/bin/env bash
# Clover GNU/Linux - compose-edition.sh
# ---------------------------------------------------------------------------
# Composes the package list of an edition from the declarative layers in
# config/layers/ (architecture by layers):
#
#   config/layers/00-base-core             Devuan Excalibur + SysVinit + tools
#   config/layers/10-kernel-standard       current kernel from backports
#   config/layers/10-kernel-lts            LTS kernel only (Summit/Server)
#   config/layers/20-de-plasma6            KDE Plasma 6 desktop
#   config/layers/20-de-trinity            Trinity Desktop (TDE)
#   config/layers/20-de-openbox            OpenBox + Polybar + LightDM
#   config/layers/20-headless-server       Servermaster (headless)
#   config/layers/25-netinstall            Netinstall live environment
#
# Unified Lite editions compose 20-de-trinity + 20-de-openbox (both offline):
#   lite          current kernel + Trinity + OpenBox
#   summit-lite   LTS kernel + Trinity + OpenBox
#
# Usage:
#   scripts/compose-edition.sh <edition>                print the composed list
#   scripts/compose-edition.sh <edition> --check        compare with the
#                                                       packages*.list file
#   scripts/compose-edition.sh --check-all              check every edition
#   scripts/compose-edition.sh --sync <edition>         rewrite packages*.list
#   scripts/compose-edition.sh --sync-all               rewrite all lists
#
# CLOVER_LAYERS is read from config/editions/<edition>.env.
# ---------------------------------------------------------------------------
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
LAYERS_DIR="$REPO_ROOT/config/layers"
EDITIONS_DIR="$REPO_ROOT/config/editions"

EDITIONS=(desktop summit server netinstall trinity summit-trinity openbox summit-openbox lite summit-lite)

die() { echo "compose-edition: $*" >&2; exit 1; }

edition_layers() {
    local edition="$1" env_file="$EDITIONS_DIR/$1.env"
    [ -f "$env_file" ] || die "unknown edition: $edition (missing $env_file)"
    (
        # shellcheck disable=SC1090
        . "$env_file"
        printf '%s\n' "${CLOVER_LAYERS:-}"
    )
}

edition_packages_file() {
    local edition="$1" env_file="$EDITIONS_DIR/$1.env"
    (
        # shellcheck disable=SC1090
        . "$env_file"
        printf '%s\n' "${CLOVER_PACKAGES_LIST:-}"
    )
}

compose() {
    local edition="$1"
    local layers files=() layer f
    layers="$(edition_layers "$edition")"
    [ -n "$layers" ] || die "$edition: CLOVER_LAYERS is empty in config/editions/$edition.env"
    for layer in $layers; do
        f="$LAYERS_DIR/$layer/packages.list"
        [ -f "$f" ] || die "$edition: missing layer file $f"
        files+=("$f")
    done
    awk '{ sub(/#.*/, ""); if (NF) { p = $1; if (!(p in seen)) { seen[p] = 1; print p } } }' "${files[@]}"
}

resolve_packages_file() {
    local edition="$1" rel
    rel="$(edition_packages_file "$edition")"
    [ -n "$rel" ] || die "$edition: CLOVER_PACKAGES_LIST is empty"
    case "$rel" in
        /*) printf '%s\n' "$rel" ;;
        *)  printf '%s\n' "$REPO_ROOT/$rel" ;;
    esac
}

check_edition() {
    local edition="$1" target composed actual
    target="$(resolve_packages_file "$edition")"
    [ -f "$target" ] || die "$edition: packages list missing: $target"
    composed="$(compose "$edition")"
    actual="$(awk '{ sub(/#.*/, ""); if (NF) print $1 }' "$target")"
    if [ "$composed" = "$actual" ]; then
        echo "OK   $edition: $target matches layers ($(printf '%s\n' "$composed" | wc -l | tr -d ' ') packages)"
        return 0
    fi
    echo "FAIL $edition: $target differs from config/layers composition" >&2
    diff -u <(printf '%s\n' "$actual") <(printf '%s\n' "$composed") >&2 || true
    return 1
}

sync_edition() {
    local edition="$1" target composed tmp
    target="$(resolve_packages_file "$edition")"
    composed="$(compose "$edition")"
    tmp="$(mktemp "${target}.XXXXXX")"
    {
        printf '# Clover GNU/Linux - generated package list for edition: %s\n' "$edition"
        printf '# Source of truth: config/layers/* (composed by scripts/compose-edition.sh).\n'
        printf '# Re-generate with: scripts/compose-edition.sh --sync %s\n' "$edition"
        printf '# Base: Devuan Excalibur with SysVinit; systemd is never included.\n\n'
        printf '%s\n' "$composed"
    } > "$tmp"
    mv -f "$tmp" "$target"
    echo "SYNC $edition: $target ($(printf '%s\n' "$composed" | wc -l | tr -d ' ') packages)"
}

usage() {
    sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'
}

case "${1:-}" in
    ""|-h|--help)
        usage
        exit 0
        ;;
    --check-all)
        rc=0
        for ed in "${EDITIONS[@]}"; do
            check_edition "$ed" || rc=1
        done
        exit "$rc"
        ;;
    --sync-all)
        for ed in "${EDITIONS[@]}"; do
            sync_edition "$ed"
        done
        exit 0
        ;;
    --sync)
        [ -n "${2:-}" ] || die "--sync needs an edition"
        sync_edition "$2"
        exit 0
        ;;
esac

edition="$1"
shift
if [ "${1:-}" = "--check" ]; then
    check_edition "$edition"
else
    compose "$edition"
fi

#!/usr/bin/env bash
# Wolf-Fi (wolf-fi) - build.sh
# ---------------------------------------------------------------------------
# Orquestrador principal: executa as 3 etapas em ordem e garante que nenhuma
# montagem fique presa (trap de desmontagem segura em EXIT/INT/TERM).
#
#   sudo ./scripts/build.sh
#
# Variáveis úteis:
#   WOLF_FI_DIR=dist            diretório de saída da ISO
#   WOLF_FI_WORK=/tmp/wolf-fi-build  diretório de trabalho
#   WOLF_FI_SQUASH_COMP=zstd    zstd | xz
#   WOLF_FI_ZSTD_LEVEL=19       nível de compressão zstd
#   WOLF_FI_MAX_ISO_MB=2050     limite rígido de tamanho da ISO
#   WOLF_FI_ISO_NAME=...        nome do arquivo ISO (padrão: wolf-fi-amd64.iso)
# ---------------------------------------------------------------------------
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# shellcheck source=scripts/edition.sh
. "$SCRIPT_DIR/edition.sh"
wolf_fi_load_edition "$REPO_ROOT" || exit 1

if [ -z "${WOLF_FI_WORK:-}" ]; then
    if [ "$WOLF_FI_EDITION" = "desktop" ]; then
        WOLF_FI_WORK="/tmp/wolf-fi-build"
    else
        WOLF_FI_WORK="/tmp/wolf-fi-build-$WOLF_FI_EDITION"
    fi
fi
export WOLF_FI_WORK
export WOLF_FI_DIST="${WOLF_FI_DIST:-$REPO_ROOT/dist}"
export WOLF_FI_MAX_ISO_MB="${WOLF_FI_MAX_ISO_MB:-2050}"
CHROOT_DIR="$WOLF_FI_WORK/chroot"
LOG_DIR="$WOLF_FI_WORK/logs"

log() { printf '\033[1;34m[wolf-fi]\033[0m %s\n' "$*"; }

# --- Build reproduzível: SOURCE_DATE_EPOCH fixo (git HEAD por padrão) ---
if [ -z "${SOURCE_DATE_EPOCH:-}" ]; then
    SOURCE_DATE_EPOCH="$(git -C "$REPO_ROOT" log -1 --format=%ct 2>/dev/null || date +%s)"
fi
export SOURCE_DATE_EPOCH
export LC_ALL=C TZ=UTC
umask 022
log "Build reproduzível: SOURCE_DATE_EPOCH=$SOURCE_DATE_EPOCH"

# --- Verificação de root ---
if [ "$(id -u)" -ne 0 ]; then
    echo "ERRO: o build precisa de root (debootstrap, chroot e montagens)." >&2
    echo "Use: sudo env WOLF_FI_DIST=$WOLF_FI_DIST $0" >&2
    exit 1
fi

# --- Trap de desmontagem segura ---
SAFE_UMOUNT() {
    local d tries
    for d in "$CHROOT_DIR/dev/pts" "$CHROOT_DIR/dev" "$CHROOT_DIR/proc" "$CHROOT_DIR/sys" "$CHROOT_DIR/run"; do
        tries=0
        while mountpoint -q "$d" 2>/dev/null && [ "$tries" -lt 3 ]; do
            umount "$d" 2>/dev/null || umount -l "$d" 2>/dev/null || true
            tries=$((tries + 1))
            sleep 0.3
        done
        if mountpoint -q "$d" 2>/dev/null; then
            printf '\033[1;33m[wolf-fi]\033[0m AVISO: não foi possível desmontar %s\n' "$d" >&2
        fi
    done
}

on_error() {
    local code=$?
    printf '\033[1;31m[wolf-fi] ERRO na linha %s (código %s). Desmontando...\033[0m\n' "${BASH_LINENO[0]:-?}" "$code" >&2
    SAFE_UMOUNT
    exit "$code"
}

trap SAFE_UMOUNT EXIT
trap SAFE_UMOUNT INT TERM
trap on_error ERR

# Garante que não há mounts presos de uma execução anterior.
SAFE_UMOUNT

mkdir -p "$WOLF_FI_WORK" "$LOG_DIR" "$WOLF_FI_DIST"

run_step() {
    local script="$1" name
    name="$(basename "$script" .sh)"
    log "=== $name ==="
    # pipefail está ativo: se a etapa falhar, o pipeline falha.
    bash "$script" 2>&1 | tee "$LOG_DIR/$name.log"
}

log "Edição: $WOLF_FI_EDITION_NAME ($WOLF_FI_EDITION_KIND) · ISO: $WOLF_FI_ISO_NAME · kernel: $WOLF_FI_KERNEL"
T0=$(date +%s)
run_step "$SCRIPT_DIR/01-debootstrap.sh"
run_step "$SCRIPT_DIR/02-chroot-setup.sh"
# A etapa 02 já desmonta o chroot; por segurança, garante antes do SquashFS.
SAFE_UMOUNT
run_step "$SCRIPT_DIR/03-build-iso.sh"
SAFE_UMOUNT
T1=$(date +%s)

ISO_FILE="$WOLF_FI_DIST/$WOLF_FI_ISO_NAME"
log "Build concluído em $((T1 - T0))s"
if [ -f "$ISO_FILE" ]; then
    log "ISO: $ISO_FILE ($(du -h "$ISO_FILE" | cut -f1))"
    log "Artefatos em $WOLF_FI_DIST:"
    ls -1 "$WOLF_FI_DIST" | sed 's/^/  - /'
fi

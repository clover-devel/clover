#!/usr/bin/env bash
# Wolf-Fi (wolf-fi) - 03-build-iso.sh
# ---------------------------------------------------------------------------
# Gera a ISO híbrida (BIOS + UEFI) do Wolf-Fi (Devuan Excalibur + SysVinit):
#   - Limpeza final rigorosa do chroot antes do SquashFS
#   - SquashFS com zstd nível 19 (máxima compressão)
#   - Copia kernel e initramfs (live-boot) para /live
#   - Cria grub.cfg com as entradas Live (live-config-sysvinit + usuário wolf-fi)
#   - Gera packages.manifest e backports.policy (dentro e fora da ISO)
#   - Empacota com grub-mkrescue (xorriso): híbrida BIOS+UEFI
#   - Gera SHA256SUMS e verifica o limite (2050 MB por padrão)
# ---------------------------------------------------------------------------
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# shellcheck source=scripts/edition.sh
. "$SCRIPT_DIR/edition.sh"
wolf_fi_load_edition "$REPO_ROOT" || exit 1

# Reproducible builds: fixed SOURCE_DATE_EPOCH (git HEAD by default), UTC and
# deterministic SquashFS/ISO timestamps. Override SOURCE_DATE_EPOCH if needed.
if [ -z "${SOURCE_DATE_EPOCH:-}" ]; then
    SOURCE_DATE_EPOCH="$(git -C "$REPO_ROOT" log -1 --format=%ct 2>/dev/null || date +%s)"
fi
export SOURCE_DATE_EPOCH
export LC_ALL=C TZ=UTC
umask 022
SOURCE_DATE_ISO="$(date -u -d "@$SOURCE_DATE_EPOCH" +%Y%m%d%H%M%S00 2>/dev/null || date -u +%Y%m%d%H%M%S00)"

WORK_DIR="${WOLF_FI_WORK:-/tmp/wolf-fi-build}"
CHROOT_DIR="$WORK_DIR/chroot"
ISO_DIR="$WORK_DIR/iso"
DIST_DIR="${WOLF_FI_DIST:-$REPO_ROOT/dist}"
ISO_NAME="${WOLF_FI_ISO_NAME:-wolf-fi-amd64.iso}"
ISO_PATH="$DIST_DIR/$ISO_NAME"
MANIFEST_NAME="packages.manifest"
POLICY_NAME="backports.policy"

# Compressão: zstd nível 19 (pode trocar para xz com BCJ x86 se preferir).
SQUASH_COMP="${WOLF_FI_SQUASH_COMP:-zstd}"
ZSTD_LEVEL="${WOLF_FI_ZSTD_LEVEL:-19}"
SQUASH_BLOCK="${WOLF_FI_SQUASH_BLOCK:-1M}"

# Limite duro: 2050 MB (decimal). Alvo: ~1,94 GB.
MAX_ISO_MB="${WOLF_FI_MAX_ISO_MB:-2050}"
MAX_ISO_BYTES=$(( MAX_ISO_MB * 1000000 ))

log() { printf '\033[1;34m[wolf-fi]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[wolf-fi]\033[0m %s\n' "$*"; }
die() { echo "ERRO: $*" >&2; exit 1; }

if [ "$(id -u)" -ne 0 ]; then
    echo "ERRO: execute como root (sudo $0)." >&2
    exit 1
fi
[ -d "$CHROOT_DIR" ] || die "chroot não existe. Rode as etapas 01 e 02 antes."

# Verifica dependências do host.
for tool in mksquashfs grub-mkrescue xorriso sha256sum; do
    command -v "$tool" >/dev/null 2>&1 || \
        die "'$tool' não encontrado no host. Instale: sudo apt-get install squashfs-tools grub-pc-bin grub-efi-amd64-bin xorriso mtools coreutils"
done

# Nada pode estar montado dentro do chroot ao gerar o SquashFS.
for d in "$CHROOT_DIR/proc" "$CHROOT_DIR/sys" "$CHROOT_DIR/dev" "$CHROOT_DIR/dev/pts" "$CHROOT_DIR/run"; do
    if mountpoint -q "$d" 2>/dev/null; then
        die "$d ainda está montado. Desmonte antes de gerar o SquashFS (ou rode make clean)."
    fi
done

# --- Limpeza final antes do mksquashfs (idempotente) ---
log "Limpeza final do chroot antes do SquashFS..."
rm -rf "$CHROOT_DIR"/var/cache/apt/* \
       "$CHROOT_DIR"/var/lib/apt/lists/* \
       "$CHROOT_DIR"/var/cache/debconf/*-old \
       "$CHROOT_DIR"/var/tmp/* \
       "$CHROOT_DIR"/tmp/* \
       "$CHROOT_DIR"/usr/share/man/* \
       "$CHROOT_DIR"/usr/share/info/* \
       "$CHROOT_DIR"/var/log/* 2>/dev/null || true
# Docs: mantém apenas copyright.
if [ -d "$CHROOT_DIR/usr/share/doc" ]; then
    # Mantém apenas o arquivo copyright de cada pacote (sem {} aninhado no find).
    while IFS= read -r docdir; do
        find "$docdir" -mindepth 1 -maxdepth 1 ! -name copyright -exec rm -rf {} +
    done < <(find "$CHROOT_DIR/usr/share/doc" -mindepth 1 -maxdepth 1 -type d)
fi
# Locales de mensagens: só pt_BR, en_US, en/pt e C.
if [ -d "$CHROOT_DIR/usr/share/locale" ]; then
    find "$CHROOT_DIR/usr/share/locale" -mindepth 1 -maxdepth 1 -type d \
        ! -name 'pt_BR' ! -name 'pt' ! -name 'en' ! -name 'en_US' ! -name 'C' \
        -exec rm -rf {} +
fi
rm -f "$CHROOT_DIR/etc/resolv.conf" 2>/dev/null || true

# --- Kernel e initramfs mais recentes ---
VMLINUZ="$(ls -1 "$CHROOT_DIR"/boot/vmlinuz-* 2>/dev/null | sort -V | tail -1 || true)"
INITRD="$(ls -1 "$CHROOT_DIR"/boot/initrd.img-* 2>/dev/null | sort -V | tail -1 || true)"
[ -n "$VMLINUZ" ] && [ -n "$INITRD" ] || \
    die "kernel/initrd não encontrados em $CHROOT_DIR/boot."
log "Kernel: $(basename "$VMLINUZ")"
log "Initrd: $(basename "$INITRD")"

# --- Prepara árvore da ISO ---
rm -rf "$ISO_DIR"
mkdir -p "$ISO_DIR/live" "$ISO_DIR/boot/grub" "$ISO_DIR/.disk" "$DIST_DIR"

# --- Manifest de pacotes instalados (dentro e fora da ISO) ---
log "Gerando packages.manifest..."
chroot "$CHROOT_DIR" dpkg-query -W -f='${Package}\t${Version}\t${Architecture}\n' \
    | LC_ALL=C sort > "$DIST_DIR/$MANIFEST_NAME"
cp "$DIST_DIR/$MANIFEST_NAME" "$ISO_DIR/.disk/packages.manifest"
log "Manifest: $(wc -l < "$DIST_DIR/$MANIFEST_NAME") pacotes."

# --- Política de backports (documentada e verificável) ---
log "Gerando backports.policy..."
{
    echo "# Wolf-Fi (wolf-fi) - Política de repositórios e backports ($WOLF_FI_EDITION_NAME)"
    echo "# Base: Devuan Excalibur estável (Debian 13 Trixie), init=sysvinit, sem systemd"
    echo "# Gerado em: $(date -u -d "@$SOURCE_DATE_EPOCH" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo
    echo "## Pinning (/etc/apt/preferences.d/99-backports) - prioridade 100 (opt-in)"
    cat "$REPO_ROOT/config/apt-preferences"
    echo
    echo "## Repositório de backports (/etc/apt/sources.list.d/excalibur-backports.list)"
    cat "$REPO_ROOT/config/excalibur-backports.list"
    echo
    echo "## Fontes principais (/etc/apt/sources.list)"
    cat "$REPO_ROOT/config/sources.list"
    echo
    echo "## Regras"
    echo "- Nada é instalado do backports por padrão (Pin-Priority: 100)."
    echo "- Instalação sob demanda: apt -t excalibur-backports install <pacote>"
    echo "- Proibido: testing/sid, fontes sem verificação de assinatura, executar scripts baixados direto na shell."
    echo "- Backports é o equivalente Devuan do trixie-backports (Trixie sem systemd)."
} > "$DIST_DIR/$POLICY_NAME"
cp "$DIST_DIR/$POLICY_NAME" "$ISO_DIR/.disk/backports.policy"

# --- SquashFS (reproduzível: SOURCE_DATE_EPOCH, zstd consistente) ---
log "Gerando SquashFS ($SQUASH_COMP, SOURCE_DATE_EPOCH=$SOURCE_DATE_EPOCH). Isso pode demorar..."
REPRO_FLAGS=()
REPRO_ENV=()
if mksquashfs -help 2>&1 | grep -q -- '-reproducible'; then
    REPRO_FLAGS+=(-reproducible)
fi
if mksquashfs -help 2>&1 | grep -q -- '-all-time'; then
    REPRO_FLAGS+=(-mkfs-time "$SOURCE_DATE_EPOCH" -all-time "$SOURCE_DATE_EPOCH")
    # mksquashfs recusa SOURCE_DATE_EPOCH no ambiente junto com -mkfs-time/-all-time.
    REPRO_ENV=(env -u SOURCE_DATE_EPOCH)
fi
SQUASH_PROCESSORS="${WOLF_FI_SQUASH_PROCESSORS:-1}"
if [ "$SQUASH_COMP" = "zstd" ]; then
    ${REPRO_ENV[@]+"${REPRO_ENV[@]}"} mksquashfs "$CHROOT_DIR" "$ISO_DIR/live/filesystem.squashfs" \
        -comp zstd -Xcompression-level "$ZSTD_LEVEL" \
        -b "$SQUASH_BLOCK" -noappend -no-progress -processors "$SQUASH_PROCESSORS" \
        ${REPRO_FLAGS[@]+"${REPRO_FLAGS[@]}"}
elif [ "$SQUASH_COMP" = "xz" ]; then
    ${REPRO_ENV[@]+"${REPRO_ENV[@]}"} mksquashfs "$CHROOT_DIR" "$ISO_DIR/live/filesystem.squashfs" \
        -comp xz -Xbcj x86 -b "$SQUASH_BLOCK" -noappend -no-progress -processors "$SQUASH_PROCESSORS" \
        ${REPRO_FLAGS[@]+"${REPRO_FLAGS[@]}"}
else
    die "WOLF_FI_SQUASH_COMP inválido: $SQUASH_COMP (use zstd ou xz)"
fi
log "SquashFS: $(du -h "$ISO_DIR/live/filesystem.squashfs" | cut -f1)"

# --- Kernel, initrd e metadados do live-boot ---
cp "$VMLINUZ" "$ISO_DIR/live/vmlinuz"
cp "$INITRD"  "$ISO_DIR/live/initrd.img"
if [ "$WOLF_FI_DESKTOP" = "1" ]; then
    case "${WOLF_FI_DESKTOP_ENV:-kde}" in
        trinity) DE_LABEL="Trinity Desktop" ;;
        openbox) DE_LABEL="OpenBox + Polybar" ;;
        *) DE_LABEL="KDE Plasma 6" ;;
    esac
    printf '%s 26.12 - Devuan Excalibur (Debian 13) - SysVinit - %s\n' "$WOLF_FI_EDITION_NAME" "$DE_LABEL" > "$ISO_DIR/.disk/info"
else
    printf '%s 26.12 - Devuan Excalibur (Debian 13) - SysVinit - Calamares console/text\n' "$WOLF_FI_EDITION_NAME" > "$ISO_DIR/.disk/info"
fi
printf 'wolf-fi\n' > "$ISO_DIR/.disk/base_installable"

# --- Tema do GRUB (o mesmo do sistema instalado) ---
mkdir -p "$ISO_DIR/boot/grub/themes"
rm -rf "$ISO_DIR/boot/grub/themes/wolf-fi"
cp -a "$REPO_ROOT/packaging/wolf-fi-base-config/boot/grub/themes/wolf-fi" \
    "$ISO_DIR/boot/grub/themes/wolf-fi"

# --- Configuração do GRUB (BIOS + UEFI) ---
# Boot normal com SysVinit (PID 1 = /sbin/init). O Desktop usa splash; o
# Server inicia em console de texto (sem ambiente gráfico).
{
    cat <<'EOF'
# Wolf-Fi OS - Live ISO boot menu (SysVinit)
# Base: Devuan Excalibur (Debian Trixie), sem systemd.
set default=0
set timeout=5
insmod all_video
insmod gfxterm
insmod gfxmenu
insmod jpeg
insmod png
set gfxmode=1920x1080,1280x1024,1024x768,auto
terminal_output gfxterm
loadfont ($root)/boot/grub/themes/wolf-fi/font.pf2
set theme=($root)/boot/grub/themes/wolf-fi/theme.txt
EOF
    if [ "$WOLF_FI_SERVER" = "1" ] || [ "$WOLF_FI_DESKTOP" = "0" ]; then
        cat <<EOF

menuentry "$WOLF_FI_EDITION_NAME Live - start (console)" --class wolf-fi --class linux {
    linux /live/vmlinuz boot=live components username=wolf-fi quiet console=tty0 zswap.enabled=0 nowatchdog
    initrd /live/initrd.img
}

menuentry "$WOLF_FI_EDITION_NAME Live - compatibility mode (nomodeset)" --class linux {
    linux /live/vmlinuz boot=live components username=wolf-fi nomodeset console=tty0 zswap.enabled=0 nowatchdog
    initrd /live/initrd.img
}

menuentry "$WOLF_FI_EDITION_NAME Live - serial console (ttyS0)" --class linux {
    linux /live/vmlinuz boot=live components username=wolf-fi console=ttyS0,115200n8 nosplash zswap.enabled=0 nowatchdog
    initrd /live/initrd.img
}
EOF
    else
        cat <<EOF

menuentry "$WOLF_FI_EDITION_NAME Live - start" --class wolf-fi --class linux {
    linux /live/vmlinuz boot=live components username=wolf-fi quiet splash zswap.enabled=0 nowatchdog
    initrd /live/initrd.img
}

menuentry "Wolf-Fi Live - compatibility mode (nomodeset, old GPUs)" --class linux {
    linux /live/vmlinuz boot=live components username=wolf-fi nomodeset zswap.enabled=0 nowatchdog
    initrd /live/initrd.img
}

menuentry "Wolf-Fi Live - serial diagnosis (console=ttyS0)" --class linux {
    linux /live/vmlinuz boot=live components username=wolf-fi console=ttyS0,115200n8 nosplash zswap.enabled=0 nowatchdog
    initrd /live/initrd.img
}
EOF
    fi
    cat <<'EOF'

menuentry "Restart" {
    reboot
}

menuentry "Shut down" {
    halt
}
EOF
} > "$ISO_DIR/boot/grub/grub.cfg"

# --- Empacota ISO híbrida BIOS+UEFI ---
log "Empacotando ISO híbrida (BIOS+UEFI) com grub-mkrescue..."
rm -f "$ISO_PATH"
# O grub-mkrescue já habilita Rock Ridge/Joliet; passar -rock aqui quebra
# ("-joliet: unknown mode '-rock'"). Só ajustamos volume e nível ISO9660.
grub-mkrescue \
    -o "$ISO_PATH" \
    "$ISO_DIR" \
    -- -volid "WOLF_FI" -compliance "iso_9660_level=3" \
    -volume_date m "$SOURCE_DATE_ISO" \
    -alter_date_r m "$SOURCE_DATE_ISO" /

# --- Checksums de todos os artefatos (ISO, manifest e policy) ---
log "Gerando SHA256SUMS..."
( cd "$DIST_DIR" && find . -maxdepth 1 -type f \( -name '*.iso' -o -name '*.manifest' -o -name '*.policy' \) -printf '%f\n' | LC_ALL=C sort | xargs -r sha256sum > SHA256SUMS )

# --- Verificação de tamanho ---
SIZE_BYTES=$(stat -c %s "$ISO_PATH")
SIZE_HUMAN=$(du -h "$ISO_PATH" | cut -f1)
log "ISO gerada: $ISO_PATH ($SIZE_HUMAN / $SIZE_BYTES bytes)"
if [ "$SIZE_BYTES" -gt "$MAX_ISO_BYTES" ]; then
    warn "ATENÇÃO: a ISO passou do limite de ${MAX_ISO_MB} MB ($SIZE_BYTES > $MAX_ISO_BYTES bytes)!"
    exit 2
fi
log "Tamanho dentro do limite (<= ${MAX_ISO_MB} MB). Etapa 03 concluída."

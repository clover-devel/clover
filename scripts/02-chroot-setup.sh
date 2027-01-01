#!/usr/bin/env bash
# Clover (clover) - 02-chroot-setup.sh
# Entra no chroot e:
#   - monta /proc, /sys, /dev, /dev/pts e /run
#   - instala os pacotes da lista enxuta (--no-install-recommends), SEM systemd
#     (extras como LibreOffice Fresh, GIMP e toolchain ficam no metapacote
#     clover-extras do repositório APT; o ISO padrão fica em ~1 GB)
#   - constrói e instala via dpkg os pacotes locais clover-base-config e clover-magic
#   - confirma o perfil de init selecionado pela edição e que não há systemd
#   - configura locales (apenas pt_BR.UTF-8 e en_US.UTF-8)
#     - habilita serviços no runlevel do init da edição (KDE/SDDM, swap live)
#   - limpa caches, docs, man e locales extras para reduzir a ISO
#   - desmonta tudo ao final (inclusive em caso de erro)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# shellcheck source=scripts/edition.sh
. "$SCRIPT_DIR/edition.sh"
clover_load_edition "$REPO_ROOT" || exit 1

WORK_DIR="${CLOVER_WORK:-/tmp/clover-build}"
CHROOT_DIR="$WORK_DIR/chroot"

log() { printf '\033[1;34m[clover]\033[0m %s\n' "$*"; }
die() { echo "ERRO: $*" >&2; exit 1; }

if [ "$(id -u)" -ne 0 ]; then
    echo "ERRO: execute como root (sudo $0)." >&2
    exit 1
fi
[ -d "$CHROOT_DIR" ] || die "chroot não existe. Rode 01-debootstrap.sh antes."

# --- Monta sistemas virtuais com desmontagem garantida ---
MOUNTED=()
cleanup() {
    set +e
    # Ordem inversa: /dev/pts antes de /dev, /run por último (evita "target is busy").
    local i
    for (( i=${#MOUNTED[@]}-1; i>=0; i-- )); do
        d="${MOUNTED[$i]}"
        if mountpoint -q "$d"; then
            umount "$d" 2>/dev/null || umount -l "$d" 2>/dev/null || true
        fi
    done
}
trap cleanup EXIT

mount_chroot() {
    mkdir -p "$CHROOT_DIR/proc" "$CHROOT_DIR/sys" "$CHROOT_DIR/dev/pts" "$CHROOT_DIR/run"
    mount -t proc  proc  "$CHROOT_DIR/proc";       MOUNTED+=("$CHROOT_DIR/proc")
    mount -t sysfs sys   "$CHROOT_DIR/sys";        MOUNTED+=("$CHROOT_DIR/sys")
    mount --bind   /dev  "$CHROOT_DIR/dev";        MOUNTED+=("$CHROOT_DIR/dev")
    mount --bind   /dev/pts "$CHROOT_DIR/dev/pts"; MOUNTED+=("$CHROOT_DIR/dev/pts")
    mount --bind   /run  "$CHROOT_DIR/run";        MOUNTED+=("$CHROOT_DIR/run")
}

log "Montando sistemas virtuais no chroot..."
mount_chroot

cp /etc/resolv.conf "$CHROOT_DIR/etc/resolv.conf" 2>/dev/null || true

# Evita perguntas do debconf durante a instalação.
export DEBIAN_FRONTEND=noninteractive
export LC_ALL=C

in_chroot() {
    chroot "$CHROOT_DIR" env DEBIAN_FRONTEND=noninteractive HOME=/root "$@"
}

# Record the edition's init before local package postinst scripts configure
# services. OpenRC is the service manager; PID 1 remains SysVinit.
mkdir -p "$CHROOT_DIR/etc/default/grub.d"
printf '# Clover GNU/Linux - init selecionado nesta edição\nINIT=%s\n' "$CLOVER_INIT_DEFAULT" \
    > "$CHROOT_DIR/etc/clover-init.conf"
if [ "$CLOVER_INIT_DEFAULT" = runit ]; then
    cat > "$CHROOT_DIR/etc/default/grub.d/99-clover-init.cfg" <<'EOF'
# The live image follows the edition's default init profile.
GRUB_CMDLINE_LINUX_DEFAULT="${GRUB_CMDLINE_LINUX_DEFAULT} init=/sbin/runit-init"
EOF
else
    rm -f "$CHROOT_DIR/etc/default/grub.d/99-clover-init.cfg"
fi

enable_service() {
    local service="$1"
    if [ "$CLOVER_INIT_DEFAULT" = openrc ]; then
        [ -x "$CHROOT_DIR/etc/init.d/$service" ] || return 0
        in_chroot rc-update add "$service" default >/dev/null \
            || die "Nao foi possivel habilitar o servico OpenRC: $service"
    else
        in_chroot update-rc.d "$service" defaults >/dev/null 2>&1 || true
    fi
}

disable_service() {
    local service="$1"
    if [ "$CLOVER_INIT_DEFAULT" = openrc ]; then
        in_chroot rc-update del "$service" default >/dev/null 2>&1 || true
    else
        in_chroot update-rc.d -f "$service" remove >/dev/null 2>&1 || true
    fi
}

# --- Atualiza índices do APT ---
log "Atualizando índices do APT..."
in_chroot apt-get update

# --- Pacotes base necessários antes do resto ---
log "Instalando pacotes base (locales, sudo, ca-certificates)..."
in_chroot apt-get install -y --no-install-recommends \
    locales sudo ca-certificates apt-utils kmod bc

# Firefox Stable is published by Mozilla, not the Devuan archive. Seed the
# exact signed source shipped by clover-base-config before resolving the
# edition package list; the later dpkg install takes ownership of these files.
install -D -m 0644 "$REPO_ROOT/packaging/clover-base-config/usr/share/keyrings/packages.mozilla.org.asc" \
    "$CHROOT_DIR/usr/share/keyrings/packages.mozilla.org.asc"
install -D -m 0644 "$REPO_ROOT/packaging/clover-base-config/etc/apt/sources.list.d/mozilla.sources" \
    "$CHROOT_DIR/etc/apt/sources.list.d/mozilla.sources"
install -D -m 0644 "$REPO_ROOT/packaging/clover-base-config/etc/apt/preferences.d/99-mozilla-firefox" \
    "$CHROOT_DIR/etc/apt/preferences.d/99-mozilla-firefox"
log "Atualizando índices com o repositório oficial assinado da Mozilla..."
in_chroot apt-get update

# --- Instala a lista enxuta de pacotes da edição ---
# A etapa 01 copiou a lista da edição para /tmp/clover-packages.list no chroot
# (comentários e linhas vazias ignorados).
mapfile -t PACKAGES < <(grep -vE '^\s*(#|$)' "$CHROOT_DIR/tmp/clover-packages.list" | sed 's/#.*//' | awk '{$1=$1};1')
log "Edição $CLOVER_EDITION_NAME: instalando ${#PACKAGES[@]} pacotes com --no-install-recommends..."
in_chroot apt-get install -y --no-install-recommends "${PACKAGES[@]}"
# Ecosystem compatibility (optional): elogind is already in the base lists;
# systemd-standalone tmpfiles/sysusers help Flatpak and rootless containers on
# a systemd-free system. Install only when the archive offers the package so a
# mirror without them never breaks the build. Check with: clover compat status
if [ -f "$REPO_ROOT/config/packages-compat.list" ]; then
    log "Verificando pacotes de compatibilidade do ecossistema (elogind/tmpfiles/sysusers)..."
    while IFS= read -r _cpkg; do
        [ -n "$_cpkg" ] || continue
        if in_chroot apt-cache show "$_cpkg" >/dev/null 2>&1; then
            in_chroot apt-get install -y --no-install-recommends "$_cpkg" \
                || log "AVISO: compat package $_cpkg not installed."
        else
            log "AVISO: compat package $_cpkg not available in the archive; skipped."
        fi
    done < <(sed 's/#.*//' "$REPO_ROOT/config/packages-compat.list" | awk 'NF {print $1}' | sort -u)
fi
# Calamares must have every mkfs tool in the live root (ext4/btrfs/xfs/vfat).
for _tool in mkfs.ext4 mkfs.vfat mkfs.btrfs mkfs.xfs; do
    in_chroot sh -c "command -v $_tool >/dev/null 2>&1" \
        || die "Ferramenta de formatacao ausente na ISO: $_tool (instale e2fsprogs/dosfstools/btrfs-progs/xfsprogs)."
done

# Extras (LibreOffice Fresh, GIMP, Inkscape, Krita, Blender, Kdenlive, OBS Studio,
# git/build-essential/cmake/gdb/python3-pip/venv): NÃO entram no ISO padrão.
# Ficam no metapacote clover-extras do repositório APT (ou na Sucuri).
# Exceção: o Clover Summit leva o LibreOffice Fresh pré-instalado.
if [ "$CLOVER_EDITION" = "summit" ] || [ "$CLOVER_LTS" = "1" ]; then
    log "$CLOVER_EDITION_NAME: instalando LibreOffice Fresh (Writer, Calc, Impress, Draw, GTK3, pt-BR)..."
    LIBREOFFICE_PKGS="libreoffice-writer libreoffice-calc libreoffice-impress libreoffice-draw libreoffice-gtk3 libreoffice-l10n-pt-br fonts-crosextra-carlito fonts-crosextra-caladea fonts-liberation"
    read -r -a LIBREOFFICE_ARR <<< "$LIBREOFFICE_PKGS"
    in_chroot apt-get install -y --no-install-recommends -t excalibur-backports "${LIBREOFFICE_ARR[@]}" \
        || in_chroot apt-get install -y --no-install-recommends "${LIBREOFFICE_ARR[@]}" \
        || die "Falha ao instalar o LibreOffice Fresh no $CLOVER_EDITION_NAME."
fi

# --- Kernel: Desktop recebe o atual dos backports + LTS da base; Summit (LTS)
# e Server ficam só no kernel LTS do Devuan estavel, mais conservador.
if [ "$CLOVER_KERNEL" = "backports" ]; then
    log "Instalando kernel atual do backports (mantendo o kernel LTS da base)..."
    in_chroot apt-get install -y --no-install-recommends -t excalibur-backports \
        linux-image-amd64 linux-headers-amd64 \
        || die "Falha ao instalar o kernel do backports."
fi
KERNELS="$(find "$CHROOT_DIR/boot" -maxdepth 1 -type f -name 'vmlinuz-*' 2>/dev/null | wc -l)"
log "Kernels no /boot: $(find "$CHROOT_DIR/boot" -maxdepth 1 -type f -name 'vmlinuz-*' -printf '%f ' 2>/dev/null)"
if [ "$CLOVER_KERNEL" = "backports" ]; then
    [ "$KERNELS" -ge 2 ] || die "Esperados 2 kernels (atual do backports + LTS da base), encontrei $KERNELS."
else
    [ "$KERNELS" -ge 1 ] || die "Esperado o kernel LTS do Devuan estavel, encontrei $KERNELS."
fi

# --- Pacotes locais do Clover (.deb construídos a partir de packaging/) ---
# Nenhuma customização é copiada "na mão" para dentro do chroot: branding,
# sysctl, zswap/swap, skel, atalhos e as ferramentas da Sucuri pertencem a
# pacotes registrados no dpkg (clover-base-config e clover-magic).
log "Construindo os pacotes locais do Clover (.deb) para $CLOVER_EDITION..."
CLOVER_EDITION="$CLOVER_EDITION" CLOVER_EDITION_NAME="$CLOVER_EDITION_NAME" \
    CLOVER_EDITION_KIND="$CLOVER_EDITION_KIND" \
    bash "$SCRIPT_DIR/make-local-pkgs.sh" "$WORK_DIR/pkgs"
rm -f "$CHROOT_DIR"/tmp/clover-*.deb "$CHROOT_DIR"/tmp/yogurt_*.deb
cp "$WORK_DIR"/pkgs/clover-*.deb "$CHROOT_DIR/tmp/"

# Pacotes locais compartilhados pelas duas edições mantidas.
LOCAL_DEBS="/tmp/clover-archive-keyring_*.deb /tmp/clover-repo_*.deb /tmp/clover-base-config_*.deb /tmp/clover-edition_*.deb /tmp/clover-calamares_*.deb"
LOCAL_PKGS="clover-archive-keyring clover-repo clover-base-config clover-edition clover-calamares"
# clover-core: shared library (libclover.sh + clover_core) and the unified
# 'clover' command. Installed on all supported editions.
LOCAL_DEBS="$LOCAL_DEBS /tmp/clover-core_*.deb"
LOCAL_PKGS="$LOCAL_PKGS clover-core"
if [ "$CLOVER_DESKTOP" = "1" ]; then
    cp "$WORK_DIR"/pkgs/yogurt_*.deb "$CHROOT_DIR/tmp/"
    LOCAL_DEBS="$LOCAL_DEBS /tmp/clover-magic_*.deb /tmp/yogurt_*.deb /tmp/clover-conky_*.deb /tmp/clover-snapshot_*.deb /tmp/clover-power_*.deb"
    LOCAL_PKGS="$LOCAL_PKGS clover-magic yogurt clover-conky clover-snapshot clover-power"
    LOCAL_DEBS="$LOCAL_DEBS /tmp/clover-ui_*.deb /tmp/clover-apt-guard_*.deb"
    LOCAL_PKGS="$LOCAL_PKGS clover-ui clover-apt-guard"
    LOCAL_DEBS="$LOCAL_DEBS /tmp/clover-sound-models_*.deb /tmp/clover-sound_*.deb /tmp/clover-themes_*.deb"
    LOCAL_PKGS="$LOCAL_PKGS clover-sound-models clover-sound clover-themes"
    # clover-plymouth: Clover logo + SysVinit/runit command log on boot splash.
    LOCAL_DEBS="$LOCAL_DEBS /tmp/clover-plymouth_*.deb"
    LOCAL_PKGS="$LOCAL_PKGS clover-plymouth"
    LOCAL_DEBS="$LOCAL_DEBS /tmp/clover-desktop_*.deb"
    LOCAL_PKGS="$LOCAL_PKGS clover-desktop"
fi
# Release package: the marker that identifies one of the two supported ISOs.
REL_PKG="clover-${CLOVER_EDITION}-release"
if [ -n "${REL_PKG:-}" ]; then
    LOCAL_DEBS="$LOCAL_DEBS /tmp/${REL_PKG}_*.deb"
    LOCAL_PKGS="$LOCAL_PKGS $REL_PKG"
fi

log "Instalando pacotes locais do Clover ($LOCAL_PKGS) via dpkg -i..."
# --force-confnew: /etc/issue, /etc/issue.net, /etc/motd e /etc/lsb-release
# são conffiles do base-files desviados no preinst (dpkg os vê como "apagados
# por um script"); sem isso o dpkg abre prompt interativo e o dpkg -i falha.
# Com a opção, a versão nova do Clover é usada sem perguntar.
# O glob precisa ser expandido DENTRO do chroot (no host os .deb estão em $WORK_DIR/pkgs).
in_chroot sh -c "dpkg --force-confnew -i $LOCAL_DEBS" \
    || die "Falha ao instalar os pacotes locais do Clover (dpkg -i)."
# dpkg sem apt: garante que dependências declaradas não ficaram pendentes.
in_chroot dpkg --audit | grep -q . && die "dpkg --audit reportou problemas após os pacotes locais." || true
# O hook do initramfs do clover-base-config inclui modulos de MacBooks
# (teclado/touchpad/backlight) e GPUs Intel/AMD/NVIDIA; regenera todos os initrds.
log "Atualizando initramfs (modulos MacBook e GPUs antigas)..."
in_chroot update-initramfs -u -k all >/dev/null 2>&1 \
    || die "Falha ao atualizar o initramfs com o hook de hardware do Clover."
for p in $LOCAL_PKGS; do
    in_chroot dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q "install ok installed" \
        || die "Pacote local $p não ficou instalado corretamente."
done
# Import the signed system-wide Flathub remote shipped by clover-base-config.
log "Validando Flatpak e o remoto de sistema Flathub..."
in_chroot flatpak --system remotes --columns=name | grep -Fxq flathub \
    || die "O remoto de sistema Flathub não ficou configurado."
# --- Calamares: the installed image already contains its selected edition ---
CAL_SET="$CHROOT_DIR/etc/calamares/settings.conf"
CAL_PACKAGES="$CHROOT_DIR/etc/calamares/modules/packages.conf"
if [ -f "$CAL_PACKAGES" ]; then
    sed -i 's/^update_db: true$/update_db: false/' "$CAL_PACKAGES"
fi
# Both maintained editions use KDE Plasma and SDDM.
if [ "$CLOVER_DESKTOP" = "1" ]; then
    DESKTOP_SESSION="plasmax11.desktop"
    if [ -f "$CHROOT_DIR/etc/sddm.conf.d/10-clover.conf" ]; then
        sed -i "s/^Session=.*/Session=$DESKTOP_SESSION/" "$CHROOT_DIR/etc/sddm.conf.d/10-clover.conf"
    fi
fi

# Catalog AppStream only for editions that include KDE Discover.
if [ "$CLOVER_DESKTOP_ENV" = kde ]; then
    log "Baixando o catalogo AppStream da Loja (Discover)..."
    in_chroot /usr/local/bin/clover-store-catalog >/dev/null 2>&1 \
        || log "AVISO: catalogo da Loja nao baixado agora (o clover-store-catalog tenta de novo depois)."
fi
rm -f "$CHROOT_DIR"/tmp/clover-*.deb "$CHROOT_DIR"/tmp/yogurt_*.deb

# --- Repositorio APT do Clover pre-instalado no ISO e no sistema instalado ---
log "Validando o repositorio APT do Clover (lista + chave assinada)..."
[ -s "$CHROOT_DIR/etc/apt/sources.list.d/clover.list" ] \
    || die "Repositorio do Clover ausente (/etc/apt/sources.list.d/clover.list) no ISO."
[ -s "$CHROOT_DIR/usr/share/keyrings/clover-archive-keyring.gpg" ] \
    || die "Chave do repositorio do Clover ausente no ISO."
grep -q 'signed-by=/usr/share/keyrings/clover-archive-keyring.gpg' "$CHROOT_DIR/etc/apt/sources.list.d/clover.list" \
    || die "clover.list sem signed-by da chave do Clover."
grep -q 'clover-devel.github.io/clover/debian' "$CHROOT_DIR/etc/apt/sources.list.d/clover.list" \
    || die "clover.list sem a URL do repositorio oficial."
[ -s "$CHROOT_DIR/etc/apt/preferences.d/99-clover-repo" ] \
    || die "Pinning do repositorio do Clover ausente no ISO."
log "Repositorio do Clover pre-instalado: /etc/apt/sources.list.d/clover.list + chave + pin 600."

# --- Confirma a ausência de systemd e o init selecionado pela edição ---
log "Verificando init $CLOVER_INIT_DEFAULT e ausência de systemd..."
if in_chroot dpkg-query -W -f='${Status}\n' systemd 2>/dev/null | grep -q "install ok installed"; then
    die "O pacote systemd foi instalado! Algo puxou systemd como dependência. Abortando."
fi
case "$CLOVER_INIT_DEFAULT" in
    sysvinit)
        INIT_PACKAGES=(sysvinit-core sysv-rc live-config-sysvinit)
        ;;
    openrc)
        INIT_PACKAGES=(sysvinit-core openrc live-config-sysvinit)
        ;;
    runit)
        INIT_PACKAGES=(runit-init runit sysv-rc live-config-runit)
        ;;
    *) die "init padrão inválido na edição: $CLOVER_INIT_DEFAULT" ;;
esac
for package in "${INIT_PACKAGES[@]}"; do
    in_chroot dpkg-query -W -f='${Status}\n' "$package" 2>/dev/null | grep -q "install ok installed" \
        || die "Pacote obrigatório do init não está instalado: $package"
done
for osr in "$CHROOT_DIR/etc/os-release" "$CHROOT_DIR/usr/lib/os-release"; do
    [ -f "$osr" ] && sed -i "s/^INIT=.*/INIT=$CLOVER_INIT_DEFAULT/" "$osr"
done

# --- Locales: en_US.UTF-8 default, pt_BR.UTF-8 available (universal) ---
log "Configuring locales (en_US.UTF-8 default, pt_BR.UTF-8 available)..."
cat > "$CHROOT_DIR/etc/locale.gen" <<'EOF'
pt_BR.UTF-8 UTF-8
en_US.UTF-8 UTF-8
EOF
in_chroot locale-gen
cat > "$CHROOT_DIR/etc/default/locale" <<'EOF'
LANG=en_US.UTF-8
LANGUAGE=en_US
EOF
# Universal keyboard default (US). The user changes it in Calamares or Settings.
if [ -f "$CHROOT_DIR/etc/default/keyboard" ]; then
    sed -i 's/^XKBLAYOUT=.*/XKBLAYOUT="us"/' "$CHROOT_DIR/etc/default/keyboard" || true
    sed -i 's/^XKBVARIANT=.*/XKBVARIANT=""/' "$CHROOT_DIR/etc/default/keyboard" || true
fi

# --- Serviços habilitados para o init da edição ---
# The live ISO has no persistent swap backing, so it uses zram. Calamares
# switches the installed system to zswap with clover-swapfile.
printf 'MODE=zram\n' > "$CHROOT_DIR/etc/default/clover-swap"
disable_service clover-swapfile
if [ "$CLOVER_DESKTOP" = "1" ]; then
    DM_SERVICE="sddm"
    log "Habilitando serviços do desktop para $CLOVER_INIT_DEFAULT ($DM_SERVICE, network-manager, zram live)..."
    if [ "$CLOVER_INIT_DEFAULT" = openrc ]; then
        for service in network-manager "$DM_SERVICE"; do
            [ -x "$CHROOT_DIR/etc/init.d/$service" ] \
                || die "Script de servico OpenRC obrigatorio ausente: $service"
        done
    fi
    enable_service network-manager
    enable_service "$DM_SERVICE"
    if [ "$DM_SERVICE" != "sddm" ]; then
        disable_service sddm
    fi
fi
for service in zramswap clover-bootcheck clover-shutdown live-config cron elogind dbus; do
    enable_service "$service"
done
if [ "$CLOVER_INIT_DEFAULT" = openrc ]; then
    for service in elogind dbus; do
        [ -x "$CHROOT_DIR/etc/init.d/$service" ] \
            || die "Script de servico OpenRC obrigatorio ausente: $service"
    done
fi
for service in power-profiles-daemon clover-thermal cups polkitd apparmor chrony; do
    [ -x "$CHROOT_DIR/etc/init.d/$service" ] && enable_service "$service"
done
# No sistema live, o network-manager cuida da rede; o ifupdown não é necessário.
disable_service networking

in_chroot update-grub

# --- Remover qualquer resquício de telemetria / pacotes proibidos ---
log "Garantindo ausência do snapd..."
in_chroot apt-get purge -y snapd 2>/dev/null || true

# --- Limpeza rigorosa para reduzir a ISO ---
log "Limpando caches, documentação, man pages e locales extras..."
in_chroot apt-get autoremove --purge -y
in_chroot apt-get clean

# Caches e listas do APT.
rm -rf "$CHROOT_DIR"/var/cache/apt/* \
       "$CHROOT_DIR"/var/cache/apt/archives/partial/* \
       "$CHROOT_DIR"/var/lib/apt/lists/* \
       "$CHROOT_DIR"/var/lib/apt/lists/partial/* \
       "$CHROOT_DIR"/var/cache/debconf/*-old \
       "$CHROOT_DIR"/var/cache/ldconfig/aux-cache \
       "$CHROOT_DIR"/var/cache/fontconfig/* \
       "$CHROOT_DIR"/var/tmp/* \
       "$CHROOT_DIR"/tmp/* \
       "$CHROOT_DIR"/root/.bash_history \
       "$CHROOT_DIR"/home/*/.bash_history 2>/dev/null || true

# Documentação: remove tudo, mantém apenas copyright dos pacotes.
if [ -d "$CHROOT_DIR/usr/share/doc" ]; then
    # Mantém apenas o arquivo copyright de cada pacote (sem {} aninhado no find).
    while IFS= read -r docdir; do
        find "$docdir" -mindepth 1 -maxdepth 1 ! -name copyright -exec rm -rf {} +
    done < <(find "$CHROOT_DIR/usr/share/doc" -mindepth 1 -maxdepth 1 -type d)
fi

# Man pages e info.
rm -rf "$CHROOT_DIR"/usr/share/man/* \
       "$CHROOT_DIR"/usr/share/info/* \
       "$CHROOT_DIR"/usr/share/groff/* \
       "$CHROOT_DIR"/usr/share/lintian/* \
       "$CHROOT_DIR"/usr/share/bash-completion/completions 2>/dev/null || true

# Locales de mensagens: mantém apenas pt_BR, en_US e o container "en"/"C".
if [ -d "$CHROOT_DIR/usr/share/locale" ]; then
    find "$CHROOT_DIR/usr/share/locale" -mindepth 1 -maxdepth 1 -type d \
        ! -name 'pt_BR' ! -name 'pt' ! -name 'en' ! -name 'en_US' ! -name 'C' \
        -exec rm -rf {} +
fi

# Limpa logs e arquivos específicos da máquina de build.
find "$CHROOT_DIR/var/log" -type f -exec truncate -s 0 {} + 2>/dev/null || true
rm -f "$CHROOT_DIR/etc/machine-id" \
      "$CHROOT_DIR/var/lib/dbus/machine-id" \
      "$CHROOT_DIR/etc/ssh/ssh_host_"* \
      "$CHROOT_DIR/etc/resolv.conf" \
      "$CHROOT_DIR/tmp/clover-packages.list" 2>/dev/null || true
# /etc/machine-id precisa de um ID valido (32 hex): um arquivo vazio faz o
# elogind falhar ao iniciar. O D-Bus gera o mesmo ID em /var/lib/dbus.
MACHINE_ID="$(od -An -N16 -tx1 /dev/urandom 2>/dev/null | tr -d ' \n')"
[ "${#MACHINE_ID}" -eq 32 ] || MACHINE_ID="$(printf '%s' "$(date +%s%N 2>/dev/null)-clover" | sha256sum | cut -c1-32)"
printf '%s\n' "$MACHINE_ID" > "$CHROOT_DIR/etc/machine-id"
chmod 0444 "$CHROOT_DIR/etc/machine-id"
mkdir -p "$CHROOT_DIR/var/lib/dbus" 2>/dev/null || true
printf '%s\n' "$MACHINE_ID" > "$CHROOT_DIR/var/lib/dbus/machine-id"
chmod 0444 "$CHROOT_DIR/var/lib/dbus/machine-id"

# Garante que o usuário live não fica com histórico ou cache.
rm -rf "$CHROOT_DIR"/root/.cache "$CHROOT_DIR"/root/.local/share/* 2>/dev/null || true

log "Etapa 02 concluída ($CLOVER_EDITION_NAME). Tamanho atual do chroot: $(du -sh "$CHROOT_DIR" | cut -f1)"

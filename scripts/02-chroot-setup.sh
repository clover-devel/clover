#!/usr/bin/env bash
# Wolf-Fi (wolf-fi) - 02-chroot-setup.sh
# ---------------------------------------------------------------------------
# Entra no chroot e:
#   - monta /proc, /sys, /dev, /dev/pts e /run
#   - instala os pacotes da lista enxuta (--no-install-recommends), SEM systemd
#     (extras como LibreOffice Fresh, GIMP e toolchain ficam no metapacote
#     wolf-fi-extras do repositório APT; o ISO padrão fica em ~1 GB)
#   - constrói e instala via dpkg os pacotes locais wolf-fi-base-config e wolf-fi-magic
#   - confirma que o init é o SysVinit (sysvinit-core) e que não há systemd
#   - configura locales (apenas pt_BR.UTF-8 e en_US.UTF-8)
#   - habilita serviços com update-rc.d (SDDM no KDE, TLP, network-manager, zramswap, live-config)
#   - registra o Flathub no Flatpak do sistema (sem systemd)
#   - limpa caches, docs, man e locales extras para reduzir a ISO
#   - desmonta tudo ao final (inclusive em caso de erro)
# ---------------------------------------------------------------------------
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# shellcheck source=scripts/edition.sh
. "$SCRIPT_DIR/edition.sh"
wolf_fi_load_edition "$REPO_ROOT" || exit 1

WORK_DIR="${WOLF_FI_WORK:-/tmp/wolf-fi-build}"
CHROOT_DIR="$WORK_DIR/chroot"

log() { printf '\033[1;34m[wolf-fi]\033[0m %s\n' "$*"; }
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

# --- Atualiza índices do APT ---
log "Atualizando índices do APT..."
in_chroot apt-get update

# --- Pacotes base necessários antes do resto ---
log "Instalando pacotes base (locales, sudo, ca-certificates)..."
in_chroot apt-get install -y --no-install-recommends \
    locales sudo ca-certificates apt-utils kmod bc

# --- Instala a lista enxuta de pacotes da edição ---
# A etapa 01 copiou a lista da edição para /tmp/wolf-fi-packages.list no chroot
# (comentários e linhas vazias ignorados).
mapfile -t PACKAGES < <(grep -vE '^\s*(#|$)' "$CHROOT_DIR/tmp/wolf-fi-packages.list" | sed 's/#.*//' | awk '{$1=$1};1')
log "Edição $WOLF_FI_EDITION_NAME: instalando ${#PACKAGES[@]} pacotes com --no-install-recommends..."
in_chroot apt-get install -y --no-install-recommends "${PACKAGES[@]}"
# Ecosystem compatibility (optional): elogind is already in the base lists;
# systemd-standalone tmpfiles/sysusers help Flatpak and rootless containers on
# a systemd-free system. Install only when the archive offers the package so a
# mirror without them never breaks the build. Check with: wolf-fi compat status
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
# Ficam no metapacote wolf-fi-extras do repositório APT (ou na Sucuri).
# Exceção: o Wolf-Fi Summit leva o LibreOffice Fresh pré-instalado.
if [ "$WOLF_FI_EDITION" = "summit" ] || [ "$WOLF_FI_LTS" = "1" ]; then
    log "$WOLF_FI_EDITION_NAME: instalando LibreOffice Fresh (Writer, Calc, Impress, Draw, GTK3, pt-BR)..."
    LIBREOFFICE_PKGS="libreoffice-writer libreoffice-calc libreoffice-impress libreoffice-draw libreoffice-gtk3 libreoffice-l10n-pt-br fonts-crosextra-carlito fonts-crosextra-caladea fonts-liberation"
    read -r -a LIBREOFFICE_ARR <<< "$LIBREOFFICE_PKGS"
    in_chroot apt-get install -y --no-install-recommends -t excalibur-backports "${LIBREOFFICE_ARR[@]}" \
        || in_chroot apt-get install -y --no-install-recommends "${LIBREOFFICE_ARR[@]}" \
        || die "Falha ao instalar o LibreOffice Fresh no $WOLF_FI_EDITION_NAME."
fi

# --- Kernel: Desktop recebe o atual dos backports + LTS da base; Summit (LTS)
# e Server ficam só no kernel LTS do Devuan estavel, mais conservador.
if [ "$WOLF_FI_KERNEL" = "backports" ]; then
    log "Instalando kernel atual do backports (mantendo o kernel LTS da base)..."
    in_chroot apt-get install -y --no-install-recommends -t excalibur-backports \
        linux-image-amd64 linux-headers-amd64 \
        || die "Falha ao instalar o kernel do backports."
fi
KERNELS="$(find "$CHROOT_DIR/boot" -maxdepth 1 -type f -name 'vmlinuz-*' 2>/dev/null | wc -l)"
log "Kernels no /boot: $(find "$CHROOT_DIR/boot" -maxdepth 1 -type f -name 'vmlinuz-*' -printf '%f ' 2>/dev/null)"
if [ "$WOLF_FI_KERNEL" = "backports" ]; then
    [ "$KERNELS" -ge 2 ] || die "Esperados 2 kernels (atual do backports + LTS da base), encontrei $KERNELS."
else
    [ "$KERNELS" -ge 1 ] || die "Esperado o kernel LTS do Devuan estavel, encontrei $KERNELS."
fi

# --- Pacotes locais do Wolf-Fi (.deb construídos a partir de packaging/) ---
# Nenhuma customização é copiada "na mão" para dentro do chroot: branding,
# sysctl, zram, skel, atalhos e as ferramentas da Sucuri pertencem a
# pacotes registrados no dpkg (wolf-fi-base-config e wolf-fi-magic).
log "Construindo os pacotes locais do Wolf-Fi (.deb) para $WOLF_FI_EDITION..."
WOLF_FI_EDITION="$WOLF_FI_EDITION" WOLF_FI_EDITION_NAME="$WOLF_FI_EDITION_NAME" \
    WOLF_FI_EDITION_KIND="$WOLF_FI_EDITION_KIND" \
    bash "$SCRIPT_DIR/make-local-pkgs.sh" "$WORK_DIR/pkgs"
rm -f "$CHROOT_DIR"/tmp/wolf-fi-*.deb "$CHROOT_DIR"/tmp/yogurt_*.deb
cp "$WORK_DIR"/pkgs/wolf-fi-*.deb "$CHROOT_DIR/tmp/"

# Pacotes locais por edição: o Desktop/Summit leva o desktop inteiro (Central,
# tema, Calamares, Yogurt); o Server leva base config, edição, Calamares e os
# helpers do wolf-fi-server, sem KDE, sem Central GTK e sem Yogurt.
LOCAL_DEBS="/tmp/wolf-fi-archive-keyring_*.deb /tmp/wolf-fi-repo_*.deb /tmp/wolf-fi-base-config_*.deb /tmp/wolf-fi-edition_*.deb /tmp/wolf-fi-calamares_*.deb"
LOCAL_PKGS="wolf-fi-archive-keyring wolf-fi-repo wolf-fi-base-config wolf-fi-edition wolf-fi-calamares"
# wolf-fi-core: shared library (libwolf_fi.sh + wolf_fi_core) and the unified
# 'wolf-fi' command. Installed on every edition (Desktop, Summit, Server, Netinstall).
LOCAL_DEBS="$LOCAL_DEBS /tmp/wolf-fi-core_*.deb"
LOCAL_PKGS="$LOCAL_PKGS wolf-fi-core"
if [ "$WOLF_FI_DESKTOP" = "1" ] && [ "$WOLF_FI_EDITION" != "netinstall" ]; then
    cp "$WORK_DIR"/pkgs/yogurt_*.deb "$CHROOT_DIR/tmp/"
    LOCAL_DEBS="$LOCAL_DEBS /tmp/wolf-fi-magic_*.deb /tmp/yogurt_*.deb /tmp/wolf-fi-conky_*.deb /tmp/wolf-fi-snapshot_*.deb /tmp/wolf-fi-power_*.deb"
    LOCAL_PKGS="$LOCAL_PKGS wolf-fi-magic yogurt wolf-fi-conky wolf-fi-snapshot wolf-fi-power"
    LOCAL_DEBS="$LOCAL_DEBS /tmp/wolf-fi-ui_*.deb /tmp/wolf-fi-apt-guard_*.deb"
    LOCAL_PKGS="$LOCAL_PKGS wolf-fi-ui wolf-fi-apt-guard"
    LOCAL_DEBS="$LOCAL_DEBS /tmp/wolf-fi-sound-models_*.deb /tmp/wolf-fi-sound_*.deb /tmp/wolf-fi-themes_*.deb"
    LOCAL_PKGS="$LOCAL_PKGS wolf-fi-sound-models wolf-fi-sound wolf-fi-themes"
    # wolf-fi-plymouth: Wolf-Fi logo + SysVinit/runit command log on boot splash.
    LOCAL_DEBS="$LOCAL_DEBS /tmp/wolf-fi-plymouth_*.deb"
    LOCAL_PKGS="$LOCAL_PKGS wolf-fi-plymouth"
    LOCAL_DEBS="$LOCAL_DEBS /tmp/wolf-fi-desktop_*.deb"
    LOCAL_PKGS="$LOCAL_PKGS wolf-fi-desktop"
fi
if [ "$WOLF_FI_SERVER" = "1" ]; then
    LOCAL_DEBS="$LOCAL_DEBS /tmp/wolf-fi-server_*.deb"
    LOCAL_PKGS="$LOCAL_PKGS wolf-fi-server"
fi
# Release package: the tag that identifies Desktop, Summit or Server.
case "$WOLF_FI_EDITION" in
    desktop|summit|server)
        REL_PKG="wolf-fi-${WOLF_FI_EDITION}-release"
        ;;
esac
if [ -n "${REL_PKG:-}" ]; then
    LOCAL_DEBS="$LOCAL_DEBS /tmp/${REL_PKG}_*.deb"
    LOCAL_PKGS="$LOCAL_PKGS $REL_PKG"
fi

log "Instalando pacotes locais do Wolf-Fi ($LOCAL_PKGS) via dpkg -i..."
# --force-confnew: /etc/issue, /etc/issue.net, /etc/motd e /etc/lsb-release
# são conffiles do base-files desviados no preinst (dpkg os vê como "apagados
# por um script"); sem isso o dpkg abre prompt interativo e o dpkg -i falha.
# Com a opção, a versão nova do Wolf-Fi é usada sem perguntar.
# O glob precisa ser expandido DENTRO do chroot (no host os .deb estão em $WORK_DIR/pkgs).
in_chroot sh -c "dpkg --force-confnew -i $LOCAL_DEBS" \
    || die "Falha ao instalar os pacotes locais do Wolf-Fi (dpkg -i)."
# dpkg sem apt: garante que dependências declaradas não ficaram pendentes.
in_chroot dpkg --audit | grep -q . && die "dpkg --audit reportou problemas após os pacotes locais." || true
# O hook do initramfs do wolf-fi-base-config inclui modulos de MacBooks
# (teclado/touchpad/backlight) e GPUs Intel/AMD/NVIDIA; regenera todos os initrds.
log "Atualizando initramfs (modulos MacBook e GPUs antigas)..."
in_chroot update-initramfs -u -k all >/dev/null 2>&1 \
    || die "Falha ao atualizar o initramfs com o hook de hardware do Wolf-Fi."
for p in $LOCAL_PKGS; do
    in_chroot dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q "install ok installed" \
        || die "Pacote local $p não ficou instalado corretamente."
done
# --- Calamares: ajustes por edicao ---
# O seletor de pacotes (netinstall) so existe na ISO Netinstall. Nas ISOs de
# edicao o sistema ja vem completo; o grupo padrao "Wolf-Fi Desktop" tentava
# instalar outra release por cima e quebrava por conflito de pacotes.
CAL_SET="$CHROOT_DIR/etc/calamares/settings.conf"
CAL_PACKAGES="$CHROOT_DIR/etc/calamares/modules/packages.conf"
if [ "$WOLF_FI_EDITION" != "netinstall" ]; then
    if [ -f "$CAL_SET" ]; then
        sed -i '/^  - netinstall$/d' "$CAL_SET"
    fi
    if [ -f "$CAL_PACKAGES" ]; then
        sed -i 's/^update_db: true$/update_db: false/' "$CAL_PACKAGES"
    fi
    log "Calamares: selecao de pacotes do netinstall desativada nesta edicao."
fi
# Live Netinstall: no release package, keep the live Netinstall identity.
if [ "$WOLF_FI_EDITION" = "netinstall" ]; then
    mkdir -p "$CHROOT_DIR/etc/wolf-fi"
    printf 'netinstall\n' > "$CHROOT_DIR/etc/wolf-fi/edition"
    in_chroot /usr/lib/wolf-fi/apply-release >/dev/null 2>&1 || true
fi
# Desktop session: KDE Plasma 6 (plasmax11) with SDDM.
if [ "$WOLF_FI_DESKTOP" = "1" ]; then
    DESKTOP_SESSION="plasmax11.desktop"
    if [ -f "$CHROOT_DIR/etc/sddm.conf.d/10-wolf-fi.conf" ]; then
        sed -i "s/^Session=.*/Session=$DESKTOP_SESSION/" "$CHROOT_DIR/etc/sddm.conf.d/10-wolf-fi.conf"
    fi
fi

# Catalogo AppStream da Loja (Discover): so no Desktop/Summit (nao no Netinstall enxuto).
if [ "$WOLF_FI_DESKTOP" = "1" ] && [ "$WOLF_FI_EDITION" != "netinstall" ]; then
    log "Baixando o catalogo AppStream da Loja (Discover)..."
    in_chroot /usr/local/bin/wolf-fi-store-catalog >/dev/null 2>&1 \
        || log "AVISO: catalogo da Loja nao baixado agora (o wolf-fi-store-catalog tenta de novo depois)."
fi
rm -f "$CHROOT_DIR"/tmp/wolf-fi-*.deb "$CHROOT_DIR"/tmp/yogurt_*.deb

# --- Repositorio APT do Wolf-Fi pre-instalado no ISO e no sistema instalado ---
log "Validando o repositorio APT do Wolf-Fi (lista + chave assinada)..."
[ -s "$CHROOT_DIR/etc/apt/sources.list.d/wolf-fi.list" ] \
    || die "Repositorio do Wolf-Fi ausente (/etc/apt/sources.list.d/wolf-fi.list) no ISO."
[ -s "$CHROOT_DIR/usr/share/keyrings/wolf-fi-archive-keyring.gpg" ] \
    || die "Chave do repositorio do Wolf-Fi ausente no ISO."
grep -q 'signed-by=/usr/share/keyrings/wolf-fi-archive-keyring.gpg' "$CHROOT_DIR/etc/apt/sources.list.d/wolf-fi.list" \
    || die "wolf-fi.list sem signed-by da chave do Wolf-Fi."
grep -q 'wolf-fi-os-maintainers.github.io/wolf-fi/debian' "$CHROOT_DIR/etc/apt/sources.list.d/wolf-fi.list" \
    || die "wolf-fi.list sem a URL do repositorio oficial."
[ -s "$CHROOT_DIR/etc/apt/preferences.d/99-wolf-fi-repo" ] \
    || die "Pinning do repositorio do Wolf-Fi ausente no ISO."
log "Repositorio do Wolf-Fi pre-instalado: /etc/apt/sources.list.d/wolf-fi.list + chave + pin 600."

# --- Confirma a ausência de systemd e a presença do SysVinit ---
log "Verificando init: SysVinit presente, systemd ausente..."
if in_chroot dpkg-query -W -f='${Status}\n' systemd 2>/dev/null | grep -q "install ok installed"; then
    die "O pacote systemd foi instalado! Algo puxou systemd como dependência. Abortando."
fi
in_chroot dpkg-query -W -f='${Status}\n' sysvinit-core 2>/dev/null | grep -q "install ok installed" \
    || die "sysvinit-core NÃO está instalado! O Wolf-Fi precisa do SysVinit."
in_chroot dpkg-query -W -f='${Status}\n' live-config-sysvinit 2>/dev/null | grep -q "install ok installed" \
    || die "live-config-sysvinit NÃO está instalado!"
log "Init confirmado: $(in_chroot dpkg-query -W -f='${Package} ${Version}' sysvinit-core)"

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

# --- Serviços (SysVinit: update-rc.d, sem systemctl) ---
if [ "$WOLF_FI_DESKTOP" = "1" ]; then
    DM_SERVICE="sddm"
    log "Habilitando serviços do desktop com update-rc.d ($DM_SERVICE, tlp, network-manager, zramswap, live-config)..."
    in_chroot update-rc.d network-manager defaults || true
    in_chroot update-rc.d "$DM_SERVICE" defaults || true
    [ -x "$CHROOT_DIR/etc/init.d/tlp" ] && in_chroot update-rc.d tlp defaults || true
    in_chroot update-rc.d zramswap defaults || true
    in_chroot update-rc.d wolf-fi-bootcheck defaults || true
    in_chroot update-rc.d wolf-fi-shutdown defaults || true
    [ -x "$CHROOT_DIR/etc/init.d/power-profiles-daemon" ] && in_chroot update-rc.d power-profiles-daemon defaults || true
    [ -x "$CHROOT_DIR/etc/init.d/wolf-fi-thermal" ] && in_chroot update-rc.d wolf-fi-thermal defaults || true
    in_chroot update-rc.d live-config defaults || true
    in_chroot update-rc.d cron defaults || true
    [ -x "$CHROOT_DIR/etc/init.d/cups" ] && in_chroot update-rc.d cups defaults || true
    in_chroot update-rc.d elogind defaults || true
    in_chroot update-rc.d dbus defaults || true
    [ -x "$CHROOT_DIR/etc/init.d/polkitd" ] && in_chroot update-rc.d polkitd defaults || true
    [ -x "$CHROOT_DIR/etc/init.d/apparmor" ] && in_chroot update-rc.d apparmor defaults || true
    [ -x "$CHROOT_DIR/etc/init.d/chrony" ] && in_chroot update-rc.d chrony defaults || true
else
    log "Habilitando serviços do servidor com update-rc.d (ssh, ufw, fail2ban, cron, live-config)..."
    in_chroot update-rc.d network-manager defaults || true
    in_chroot update-rc.d wolf-fi-shutdown defaults || true
    in_chroot update-rc.d ssh defaults || true
    [ -x "$CHROOT_DIR/etc/init.d/ufw" ] && in_chroot update-rc.d ufw defaults || true
    [ -x "$CHROOT_DIR/etc/init.d/fail2ban" ] && in_chroot update-rc.d fail2ban defaults || true
    in_chroot update-rc.d cron defaults || true
    in_chroot update-rc.d rsyslog defaults || true
    in_chroot update-rc.d zramswap defaults || true
    in_chroot update-rc.d wolf-fi-bootcheck defaults || true
    in_chroot update-rc.d live-config defaults || true
    in_chroot update-rc.d elogind defaults || true
    in_chroot update-rc.d dbus defaults || true
    [ -x "$CHROOT_DIR/etc/init.d/polkitd" ] && in_chroot update-rc.d polkitd defaults || true
    [ -x "$CHROOT_DIR/etc/init.d/apparmor" ] && in_chroot update-rc.d apparmor defaults || true
    [ -x "$CHROOT_DIR/etc/init.d/chrony" ] && in_chroot update-rc.d chrony defaults || true
fi
# No sistema live, o network-manager cuida da rede; o ifupdown não é necessário.
in_chroot update-rc.d -f networking remove 2>/dev/null || true

# --- Init padrão: SysVinit (o wolf-fi-init permite escolher runit depois) ---
printf '# Wolf-Fi OS - init selecionado nesta ISO/sistema\nINIT=sysvinit\n' \
    > "$CHROOT_DIR/etc/wolf-fi-init.conf"

# --- Remover qualquer resquício de telemetria / pacotes proibidos ---
log "Garantindo ausência de snapd (Flatpak é desejado, sem systemd)..."
in_chroot apt-get purge -y snapd 2>/dev/null || true

# --- Flathub: registro do repositório no Flatpak do sistema (SysVinit/elogind) ---
# Devuan fornece systemd-standalone-tmpfiles/systemd-standalone-sysusers para
# o Flatpak rootless; o PID 1 continua sendo sysvinit-core.
if [ "$WOLF_FI_DESKTOP" = "1" ] && [ "$WOLF_FI_EDITION" != "netinstall" ]; then
    log "Registrando o repositório Flathub no Flatpak do sistema..."
    # flatpak remote-add grava /etc/flatpak/remotes.d/flathub.flatpakrepo com a
    # chave GPG oficial; sem rede, o hook do wolf-fi-base-config repete no boot.
    in_chroot sh -c 'command -v flatpak >/dev/null 2>&1 && \
        flatpak --system remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo' \
        || log "AVISO: flathub remote-add não concluído agora (o hook do wolf-fi-base-config registra no primeiro boot)."
fi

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
      "$CHROOT_DIR/tmp/wolf-fi-packages.list" 2>/dev/null || true
# /etc/machine-id precisa de um ID valido (32 hex): um arquivo vazio faz o
# elogind falhar ao iniciar. O D-Bus gera o mesmo ID em /var/lib/dbus.
MACHINE_ID="$(od -An -N16 -tx1 /dev/urandom 2>/dev/null | tr -d ' \n')"
[ "${#MACHINE_ID}" -eq 32 ] || MACHINE_ID="$(printf '%s' "$(date +%s%N 2>/dev/null)-wolf-fi" | sha256sum | cut -c1-32)"
printf '%s\n' "$MACHINE_ID" > "$CHROOT_DIR/etc/machine-id"
chmod 0444 "$CHROOT_DIR/etc/machine-id"
mkdir -p "$CHROOT_DIR/var/lib/dbus" 2>/dev/null || true
printf '%s\n' "$MACHINE_ID" > "$CHROOT_DIR/var/lib/dbus/machine-id"
chmod 0444 "$CHROOT_DIR/var/lib/dbus/machine-id"

# Garante que o usuário live não fica com histórico ou cache.
rm -rf "$CHROOT_DIR"/root/.cache "$CHROOT_DIR"/root/.local/share/* 2>/dev/null || true

log "Etapa 02 concluída ($WOLF_FI_EDITION_NAME). Tamanho atual do chroot: $(du -sh "$CHROOT_DIR" | cut -f1)"

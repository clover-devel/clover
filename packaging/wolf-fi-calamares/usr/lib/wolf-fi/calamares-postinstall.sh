#!/bin/sh
# Wolf-Fi OS - Calamares post-install
# Runs inside the installed system's chroot (shellprocess, dontChroot: false).
# Removes live leftovers, disables live autologin and enables services with
# update-rc.d (SysVinit, without systemctl).
set -e

export PATH=/usr/sbin:/usr/bin:/sbin:/bin

pkg_installed() {
    dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q 'install ok installed'
}

# --- UEFI: coloca o sistema instalado na frente do pendrive/ISO no BootOrder ---
# O grub-install cria a entrada, mas o firmware pode continuar bootando a midia
# removivel. Esta funcao apaga entradas antigas do Wolf-Fi, cria uma nova para
# /boot/efi/EFI/debian/grubx64.efi, coloca-a em primeiro no BootOrder e a define
# como BootNext. Tudo com guardas: em BIOS ou se algo faltar, nao faz nada.
fix_uefi_boot_order() {
    [ -d /sys/firmware/efi/efivars ] || return 0
    command -v efibootmgr >/dev/null 2>&1 || return 0
    [ -d /boot/efi/EFI ] || return 0
    if [ -f /boot/efi/EFI/debian/grubx64.efi ]; then
        loader='\EFI\debian\grubx64.efi'
    elif [ -f /boot/efi/EFI/BOOT/BOOTX64.EFI ]; then
        loader='\EFI\BOOT\BOOTX64.EFI'
    else
        return 0
    fi
    esp="$(findmnt -n -o SOURCE --target /boot/efi 2>/dev/null || true)"
    [ -n "$esp" ] || esp="$(awk '$2 == "/boot/efi" { print $1; exit }' /proc/mounts 2>/dev/null || true)"
    [ -n "$esp" ] || return 0
    part="$(basename "$esp")"
    [ -r "/sys/class/block/$part/partition" ] || return 0
    partnum="$(cat "/sys/class/block/$part/partition" 2>/dev/null || true)"
    disk="$(lsblk -no PKNAME "/dev/$part" 2>/dev/null | head -n 1 || true)"
    [ -n "$partnum" ] && [ -n "$disk" ] || return 0

    # Remove entradas antigas com o mesmo nome para nao acumular duplicatas.
    for old in $(efibootmgr 2>/dev/null | awk '/^Boot[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]/ { if (index($0, "Wolf-Fi OS") > 0) { n=$1; sub(/^Boot/, "", n); sub(/\*$/, "", n); print n } }'); do
        efibootmgr -b "$old" -B >/dev/null 2>&1 || true
    done
    efibootmgr -c -w -L "Wolf-Fi OS" -d "/dev/$disk" -p "$partnum" -l "$loader" >/dev/null 2>&1 || true
    bootnum="$(efibootmgr 2>/dev/null | awk '/^Boot[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]/ { if (index($0, "Wolf-Fi OS") > 0) { n=$1; sub(/^Boot/, "", n); sub(/\*$/, "", n); print n; exit } }')"
    [ -n "$bootnum" ] || return 0
    order="$(efibootmgr 2>/dev/null | awk -v b="$bootnum" '/^BootOrder:/ { rest=""; for (i=2; i<=NF; i++) { n=split($i, p, ","); for (j=1; j<=n; j++) { if (p[j] != "" && p[j] != b && !(p[j] in seen)) { seen[p[j]]=1; rest=rest (rest=="" ? "" : ",") p[j] } } } print b (rest=="" ? "" : "," rest); exit }')"
    [ -n "$order" ] || order="$bootnum"
    efibootmgr -o "$order" >/dev/null 2>&1 || true
    efibootmgr -n "$bootnum" >/dev/null 2>&1 || true
}

# --- Edition ---
# The release package is the tag that identifies the installed system.
EDITION=""
if pkg_installed wolf-fi-summit-openbox-release; then
    EDITION=summit-openbox
elif pkg_installed wolf-fi-openbox-release; then
    EDITION=openbox
elif pkg_installed wolf-fi-summit-trinity-release; then
    EDITION=summit-trinity
elif pkg_installed wolf-fi-trinity-release; then
    EDITION=trinity
elif pkg_installed wolf-fi-summit-release; then
    EDITION=summit
elif pkg_installed wolf-fi-desktop-release; then
    EDITION=desktop
elif pkg_installed wolf-fi-server-release; then
    EDITION=server
fi
if [ -z "$EDITION" ]; then
    EDITION=desktop
    [ -r /etc/wolf-fi/edition ] && EDITION="$(cat /etc/wolf-fi/edition 2>/dev/null || echo desktop)"
fi

# Netinstall: derive the final edition from the packages the user selected.
if [ "$EDITION" = "netinstall" ]; then
    if pkg_installed wolf-fi-server; then
        EDITION=server
    elif pkg_installed plasma-desktop || pkg_installed plasma-workspace || pkg_installed kwin-x11; then
        KERNELS="$(ls /boot/vmlinuz-* 2>/dev/null | wc -l)"
        if [ "$KERNELS" -lt 2 ] && pkg_installed libreoffice-writer; then
            EDITION=summit
        else
            EDITION=desktop
        fi
    else
        EDITION=server
    fi
fi

case "$EDITION" in
    server) EDITION_NAME="Servermaster"; EDITION_KIND="Server" ;;
    summit) EDITION_NAME="Wolf-Fi Summit"; EDITION_KIND="LTS" ;;
    summit-trinity) EDITION_NAME="Wolf-Fi Summit Lite Trinity"; EDITION_KIND="LTS" ;;
    summit-openbox) EDITION_NAME="Wolf-Fi Summit Lite OpenBox"; EDITION_KIND="LTS" ;;
    trinity) EDITION_NAME="Wolf-Fi Lite Trinity"; EDITION_KIND="Lite" ;;
    openbox) EDITION_NAME="Wolf-Fi Lite OpenBox"; EDITION_KIND="Lite" ;;
    *) EDITION_NAME="Wolf-Fi OS"; EDITION_KIND="Desktop" ;;
esac

# Update the release marker, then apply the identity to os-release,
# lsb-release, issue, motd, GRUB and /etc/wolf-fi-release.
mkdir -p /etc/wolf-fi /usr/lib/wolf-fi
printf '%s\n' "$EDITION" > /etc/wolf-fi/edition
chmod 0644 /etc/wolf-fi/edition
if [ -x /usr/lib/wolf-fi/apply-release ]; then
    /usr/lib/wolf-fi/apply-release
else
    cat > /usr/lib/wolf-fi/edition <<EOF
EDITION="$EDITION"
EDITION_NAME="$EDITION_NAME"
EDITION_KIND="$EDITION_KIND"
EOF
    if [ -x /usr/lib/wolf-fi/apply-edition ]; then
        /usr/lib/wolf-fi/apply-edition
    else
        ver="$(sed -n 's/^VERSION="\(.*\)"$/\1/p' /usr/lib/os-release 2>/dev/null | head -1)"
        [ -n "$ver" ] || ver="26.12"
        for f in /etc/os-release /usr/lib/os-release; do
            [ -f "$f" ] || continue
            sed -i \
                -e "s|^NAME=.*|NAME=\"$EDITION_NAME\"|" \
                -e "s|^PRETTY_NAME=.*|PRETTY_NAME=\"$EDITION_NAME $ver\"|" \
                -e "s|^WOLF_FI_EDITION=.*|WOLF_FI_EDITION=\"$EDITION_KIND\"|" "$f"
            grep -q '^WOLF_FI_EDITION=' "$f" || printf 'WOLF_FI_EDITION="%s"\n' "$EDITION_KIND" >> "$f"
        done
        if [ -f /etc/lsb-release ]; then
            sed -i \
                -e "s|^DISTRIB_DESCRIPTION=.*|DISTRIB_DESCRIPTION=\"$EDITION_NAME $ver\"|" \
                -e "s|^DISTRIB_ID=.*|DISTRIB_ID=$EDITION_NAME|" /etc/lsb-release
        fi
    fi
fi

# --- Live system leftovers ---
rm -f /etc/sudoers.d/wolf-fi-live
# The Calamares displaymanager module writes the "Log in automatically"
# choice to /etc/sddm.conf. Save the user before removing the live file and
# write it into the installed SDDM config below.
SDDM_AUTOLOGIN_USER=""
if [ -r /etc/sddm.conf ]; then
    SDDM_AUTOLOGIN_USER="$(sed -n '/^\[Autologin\]/,/^\[/s/^[[:space:]]*User[[:space:]]*=[[:space:]]*//p' /etc/sddm.conf 2>/dev/null | head -n 1 | tr -d '\r' | sed 's/[[:space:]]*$//')"
fi
rm -f /etc/sddm.conf 2>/dev/null || true
# On Lite editions the displaymanager module does not run. The users module
# adds the new user to the "autologin" group only when "Log in automatically"
# is checked, so use that group to apply the same choice to TDM and LightDM.
AUTOLOGIN_USER=""
if [ -r /etc/group ]; then
    AUTOLOGIN_USER="$(awk -F: '$1 == "autologin" { split($4, u, ","); for (i = 1; i <= 8; i++) if (u[i] != "") { print u[i]; exit } }' /etc/group 2>/dev/null || true)"
fi
case "$AUTOLOGIN_USER" in
    ''|*[!a-zA-Z0-9_-]*) AUTOLOGIN_USER="" ;;
esac
if [ -n "$AUTOLOGIN_USER" ] && ! id "$AUTOLOGIN_USER" >/dev/null 2>&1; then
    AUTOLOGIN_USER=""
fi
rm -rf /etc/live
rm -f /etc/apt/sources.list.d/live.list 2>/dev/null || true

# Netinstall carries the signed Trinity repository so the Trinity groups can
# install; non-Trinity systems do not need it after installation.
case "$EDITION" in
    trinity|summit-trinity) ;;
    *) rm -f /etc/apt/sources.list.d/trinity.list /usr/share/keyrings/trinity-archive-keyring.gpg 2>/dev/null || true ;;
esac

if [ "$EDITION" = "server" ]; then
    # Servermaster: no desktop environment. The installer (Calamares and its
    # minimal X11 stack) is removed from the installed system.
    export DEBIAN_FRONTEND=noninteractive
    apt-get purge -y calamares wolf-fi-calamares \
        xinit openbox xserver-xorg-core xserver-xorg-input-libinput \
        xserver-xorg-video-vesa xserver-xorg-video-fbdev \
        xserver-xorg-video-ati xserver-xorg-video-nouveau >/dev/null 2>&1 || true
    apt-get autoremove --purge -y >/dev/null 2>&1 || true
    rm -rf /etc/calamares /usr/share/calamares 2>/dev/null || true
else
    case "$EDITION" in
        trinity|summit-trinity|openbox|summit-openbox)
            # Lite editions never keep SDDM: disable and remove it and its config.
            update-rc.d -f sddm remove >/dev/null 2>&1 || true
            SDDM_PURGE=""
            for p in sddm sddm-theme-breeze kde-config-sddm; do
                if pkg_installed "$p"; then SDDM_PURGE="${SDDM_PURGE:+$SDDM_PURGE }$p"; fi
            done
            if [ -n "$SDDM_PURGE" ]; then
                # shellcheck disable=SC2086
                DEBIAN_FRONTEND=noninteractive apt-get purge -y $SDDM_PURGE >/dev/null 2>&1 || true
            fi
            rm -f /etc/sddm.conf /etc/sddm.conf.d/10-wolf-fi.conf 2>/dev/null || true
            ;;
    esac
    case "$EDITION" in
        trinity|summit-trinity)
            # --- TDM (Trinity Display Manager): Wolf-Fi session and installer autologin ---
            TDM_CONF="/etc/trinity/tdm/tdmrc"
            if [ -f "$TDM_CONF" ]; then
                if [ -n "$AUTOLOGIN_USER" ]; then
                    sed -i \
                        -e 's/^AutoLoginEnable=.*/AutoLoginEnable=true/' \
                        -e 's/^AutoLoginAgain=.*/AutoLoginAgain=false/' \
                        -e "s/^AutoLoginUser=.*/AutoLoginUser=$AUTOLOGIN_USER/" \
                        "$TDM_CONF" 2>/dev/null || true
                else
                    sed -i \
                        -e 's/^AutoLoginEnable=.*/AutoLoginEnable=false/' \
                        -e 's/^AutoLoginAgain=.*/AutoLoginAgain=false/' \
                        -e 's/^AutoLoginUser=.*/AutoLoginUser=/' \
                        "$TDM_CONF" 2>/dev/null || true
                fi
                sed -i \
                    -e 's/^UserList=.*/UserList=true/' \
                    -e 's/^UserCompletion=.*/UserCompletion=true/' \
                    "$TDM_CONF" 2>/dev/null || true
                grep -q '^UserList=' "$TDM_CONF" 2>/dev/null \
                    || sed -i '/^\[X-\*-Greeter\]/a UserList=true\nUserCompletion=true' "$TDM_CONF" 2>/dev/null || true
                grep -q '^Session=' "$TDM_CONF" 2>/dev/null \
                    || sed -i '/^\[X-\*-Core\]/a Session=/etc/trinity/tdm/Xsession' "$TDM_CONF" 2>/dev/null || true
            fi
            # New users get the Wolf-Fi Trinity session from TDM.
            mkdir -p /etc/skel
            printf '[Desktop]\nSession=wolf-fi-trinity\n' > /etc/skel/.dmrc
            chmod 0644 /etc/skel/.dmrc
            ;;
        openbox|summit-openbox)
            # --- LightDM: Wolf-Fi session and installer autologin ---
            mkdir -p /etc/lightdm/lightdm.conf.d
            cat > /etc/lightdm/lightdm.conf.d/10-wolf-fi.conf <<EOF
[Seat:*]
greeter-session=lightdm-gtk-greeter
user-session=wolf-fi-openbox
EOF
            if [ -n "$AUTOLOGIN_USER" ]; then
                cat >> /etc/lightdm/lightdm.conf.d/10-wolf-fi.conf <<EOF
autologin-user=$AUTOLOGIN_USER
autologin-user-timeout=0
autologin-session=wolf-fi-openbox
EOF
            fi
            chmod 0644 /etc/lightdm/lightdm.conf.d/10-wolf-fi.conf
            # Remove any live autologin left in the main LightDM config.
            if [ -f /etc/lightdm/lightdm.conf ]; then
                sed -i -E \
                    -e 's/^[[:space:]]*#?[[:space:]]*autologin-user[[:space:]]*=.*/#autologin-user=/' \
                    -e 's/^[[:space:]]*#?[[:space:]]*autologin-user-timeout[[:space:]]*=.*/#autologin-user-timeout=/' \
                    -e 's/^[[:space:]]*#?[[:space:]]*autologin-session[[:space:]]*=.*/#autologin-session=/' \
                    /etc/lightdm/lightdm.conf 2>/dev/null || true
            fi
            mkdir -p /etc/skel
            printf '[Desktop]\nSession=wolf-fi-openbox\n' > /etc/skel/.dmrc
            chmod 0644 /etc/skel/.dmrc
            ;;
        *)
            # --- SDDM: desktop session and no live autologin ---
            # Default session for the flagship KDE edition: Session=plasmax11.desktop
            mkdir -p /etc/sddm.conf.d
            cat > /etc/sddm.conf.d/10-wolf-fi.conf <<EOF
[General]
Numlock=on

[Autologin]
Session=plasmax11.desktop
EOF
            if [ -n "$SDDM_AUTOLOGIN_USER" ]; then
                printf 'User=%s\n' "$SDDM_AUTOLOGIN_USER" >> /etc/sddm.conf.d/10-wolf-fi.conf
            fi
            cat >> /etc/sddm.conf.d/10-wolf-fi.conf <<EOF

[Theme]
Current=breeze

[Users]
HideUsers=root
MinimumUid=1000
MaximumUid=60000
RememberLastUser=true
EOF
            chmod 0644 /etc/sddm.conf.d/10-wolf-fi.conf
            # Only the X11 session (Plasma X11) is offered; wayland sessions are
            # disabled so SDDM never starts a black Wayland screen.
            for f in /usr/share/wayland-sessions/*.desktop; do
                [ -e "$f" ] || continue
                mv "$f" "$f.wolf-fi-disabled" 2>/dev/null || true
            done
            ;;
    esac
fi

# Keyboard: keep the layout chosen in Calamares. Only set a neutral default
# when no keyboard file exists (universal: US layout, user can change it).
if [ ! -f /etc/default/keyboard ]; then
    cat > /etc/default/keyboard <<'EOF'
XKBMODEL="pc105"
XKBLAYOUT="us"
XKBVARIANT=""
XKBOPTIONS=""
EOF
fi
if command -v setupcon >/dev/null 2>&1; then
    setupcon --force >/dev/null 2>&1 || true
fi

# --- machine-id valido (elogind/D-Bus nao iniciam com /etc/machine-id vazio) ---
if [ ! -s /etc/machine-id ]; then
    if [ -s /var/lib/dbus/machine-id ]; then
        cp /var/lib/dbus/machine-id /etc/machine-id
    elif command -v dbus-uuidgen >/dev/null 2>&1; then
        dbus-uuidgen --ensure=/etc/machine-id >/dev/null 2>&1 || true
    else
        _mid="$(od -An -N16 -tx1 /dev/urandom 2>/dev/null | tr -d ' \n')"
        [ "${#_mid}" -eq 32 ] && printf '%s\n' "$_mid" > /etc/machine-id
    fi
fi
[ -s /etc/machine-id ] && chmod 0444 /etc/machine-id 2>/dev/null || true
if [ ! -s /var/lib/dbus/machine-id ] && [ -s /etc/machine-id ]; then
    mkdir -p /var/lib/dbus
    cp /etc/machine-id /var/lib/dbus/machine-id 2>/dev/null || true
fi

# --- Services enabled at boot (SysVinit) ---
if [ "$EDITION" = "server" ]; then
    SERVICES="network-manager ssh ufw fail2ban cron rsyslog zramswap wolf-fi-bootcheck wolf-fi-shutdown elogind dbus polkitd apparmor chrony"
else
    DM_SERVICE="sddm"
    case "$EDITION" in
        trinity|summit-trinity) DM_SERVICE="tdm" ;;
        openbox|summit-openbox) DM_SERVICE="lightdm" ;;
    esac
    SERVICES="network-manager $DM_SERVICE zramswap wolf-fi-bootcheck wolf-fi-shutdown power-profiles-daemon wolf-fi-thermal cron cups elogind dbus polkitd apparmor chrony"
fi
for s in $SERVICES; do
    if [ -x "/etc/init.d/$s" ]; then
        update-rc.d "$s" defaults >/dev/null 2>&1 || true
    fi
done
# Lite editions do not use SDDM; make sure it is not enabled by mistake.
if [ "${DM_SERVICE:-sddm}" != "sddm" ]; then
    update-rc.d -f sddm remove >/dev/null 2>&1 || true
fi
# Repair SysVinit boot links and init script permissions (Serviceman).
if [ -x /usr/local/bin/wolf-fi-services ]; then
    /usr/local/bin/wolf-fi-services repair >/dev/null 2>&1 || true
fi
# live-config and live-boot do not exist on the installed system.
update-rc.d -f live-config remove >/dev/null 2>&1 || true
rm -f /etc/rc*.d/*live-config* /etc/rc*.d/*live-boot* 2>/dev/null || true
rm -f /etc/init.d/live-config /etc/init.d/live-boot 2>/dev/null || true

# ifupdown is not needed (NetworkManager manages the network).
update-rc.d -f networking remove >/dev/null 2>&1 || true

# --- Marker of installed system (hides installer on desktop/Sucuri) ---
mkdir -p /etc/wolf-fi
date -Is > /etc/wolf-fi/installed 2>/dev/null || echo "installed" > /etc/wolf-fi/installed
# The installer disappears for good on the installed system: Calamares and
# wolf-fi-install (binary, menu, skel shortcut and every user's Desktop).
# wolf-fi-desktop-sync also hides the menu entry with Hidden=true in case a
# package upgrade restores the .desktop.
rm -f /usr/local/bin/wolf-fi-install
rm -f /usr/share/applications/wolf-fi-install.desktop
rm -f /etc/skel/Desktop/wolf-fi-install.desktop
for home in /home/*; do
    [ -d "$home" ] || continue
    rm -f "$home/Desktop/wolf-fi-install.desktop" 2>/dev/null || true
    rm -f "$home/Área de Trabalho/wolf-fi-install.desktop" 2>/dev/null || true
done

# --- Locale: keep the one chosen in Calamares; neutral English default if empty ---
if [ ! -s /etc/default/locale ] || ! grep -q '^LANG=' /etc/default/locale 2>/dev/null; then
    cat > /etc/default/locale <<'EOF'
LANG=en_US.UTF-8
LANGUAGE=en_US
EOF
    chmod 0644 /etc/default/locale
fi
# KDE/Qt uses LANGUAGE to choose the UI language on the installed system.
if grep -q '^LANG=pt_BR' /etc/default/locale 2>/dev/null && ! grep -q '^LANGUAGE=' /etc/default/locale 2>/dev/null; then
    printf 'LANGUAGE=pt_BR:pt\n' >> /etc/default/locale
fi

# --- Wolf-Fi session in ~/.dmrc for the users created by the installer ---
USER_SESSION=""
case "$EDITION" in
    trinity|summit-trinity) USER_SESSION="wolf-fi-trinity" ;;
    openbox|summit-openbox) USER_SESSION="wolf-fi-openbox" ;;
esac
set_dmrc_session() {
    file="$1" session="$2"
    mkdir -p "$(dirname "$file")" 2>/dev/null || true
    if [ ! -f "$file" ]; then
        printf '[Desktop]\nSession=%s\n' "$session" > "$file"
    elif grep -q '^\[Desktop\]' "$file"; then
        if grep -q '^Session=' "$file"; then
            sed -i "s/^Session=.*/Session=$session/" "$file"
        else
            sed -i "/^\[Desktop\]/a Session=$session" "$file"
        fi
    else
        printf '\n[Desktop]\nSession=%s\n' "$session" >> "$file"
    fi
    chmod 0644 "$file" 2>/dev/null || true
}

# --- Standard XDG folders, Konsole profile, typography and dynamic icons ---
for home in /home/*; do
    [ -d "$home" ] || continue
    u="$(basename "$home")"
    id "$u" >/dev/null 2>&1 || continue
    if [ -n "$USER_SESSION" ] && [ -w "$home" ]; then
        set_dmrc_session "$home/.dmrc" "$USER_SESSION"
        chown "$u": "$home/.dmrc" 2>/dev/null || true
    fi
    if command -v runuser >/dev/null 2>&1; then
        runuser -u "$u" -- env HOME="$home" xdg-user-dirs-update --force >/dev/null 2>&1 || true
        if [ -x /usr/local/bin/wolf-fi-desktop-sync ]; then
            runuser -u "$u" -- env HOME="$home" /usr/local/bin/wolf-fi-desktop-sync >/dev/null 2>&1 || true
        fi
    fi
done

# --- GRUB: Wolf-Fi name + installed kernels ---
if [ -x /usr/sbin/update-grub ]; then
    /usr/sbin/update-grub >/dev/null 2>&1 || true
fi

# --- UEFI: boot no sistema instalado primeiro, nao na midia de instalacao ---
fix_uefi_boot_order || true

rm -f /var/tmp/wolf-fi-postinstall.sh 2>/dev/null || true
exit 0

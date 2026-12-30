# Wolf-Fi Server / Wolf-Fi Netinstall - login hint (live ISO and installed system)
if [ -t 1 ]; then
    edition="$(cat /etc/wolf-fi/edition 2>/dev/null || true)"
    if [ -e /run/live ] || grep -q 'boot=live' /proc/cmdline 2>/dev/null; then
        case "$edition" in
            server)
                printf 'Wolf-Fi Server live: login wolf-fi / password wolf-fi. Run "sudo wolf-fi-server-install" to install, or "wolf-fi-server --help".\n'
                ;;
            netinstall)
                printf 'Wolf-Fi Netinstall live: login wolf-fi / password wolf-fi. Run "sudo wolf-fi-server-install" to open the Calamares installer.\n'
                ;;
        esac
    else
        case "$edition" in
            server)
                printf 'Wolf-Fi Server: run "wolf-fi-server --help" (status, service, ssh, firewall, homelab, enterprise).\n'
                ;;
        esac
    fi
fi

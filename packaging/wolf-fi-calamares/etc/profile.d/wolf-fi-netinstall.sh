# Wolf-Fi Netinstall - login hint (live ISO only)
if [ -t 1 ] && [ -r /etc/wolf-fi/edition ] && [ "$(cat /etc/wolf-fi/edition 2>/dev/null)" = "netinstall" ]; then
    if [ -e /run/live ] || grep -q 'boot=live' /proc/cmdline 2>/dev/null; then
        printf 'Wolf-Fi Netinstall live (KDE enxuto): login wolf-fi / password wolf-fi. Run "sudo wolf-fi-netinstall" to open the Calamares installer.\n'
    fi
fi

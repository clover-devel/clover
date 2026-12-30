# wolf-fi-plymouth

Original Plymouth theme and init status feeder for Wolf-Fi OS.

The theme contains only the Wolf-Fi logo and uses text drawn by the Plymouth
script plugin. It does not include third-party logos or animation frames.

Features:

- Wolf-Fi logo (`usr/share/plymouth/themes/wolf-fi/images/logo.png`) on a dark
  Coast of Emerald background.
- Text-drawn Wolf-Fi progress indicator (`.`, `..`, `...`, `....`).
- `wolf-fi.script` displays a rolling status log with the active init name and
  its boot commands:
  - SysVinit: `sysvinit: running /etc/init.d/<service> start` (from
    `/etc/rcS.d` and `/etc/rc2.d`); Plymouth's own lsb hook also sends the
    `Starting ...` messages from `/etc/init.d/*`.
  - runit: `runit: supervising /etc/service` and
    `runit: sv status /etc/service/<service>` with the state from `sv status`.
- `wolf-fi-plymouth-feed` sends the messages with
  `plymouth update --status="<init>: <message>"`.
- SysVinit service `/etc/init.d/wolf-fi-plymouth-status` (rcS) and runit
  service `/etc/sv/wolf-fi-plymouth-status` start the feeder.
- initramfs script `/etc/initramfs-tools/scripts/init-bottom/zz-wolf-fi-plymouth-status`
  announces the selected init before switch_root.

Files:

- `/usr/share/plymouth/themes/wolf-fi/wolf-fi.plymouth`
- `/usr/share/plymouth/themes/wolf-fi/wolf-fi.script`
- `/usr/share/plymouth/themes/wolf-fi/images/logo.png`
- `/usr/lib/wolf-fi/wolf-fi-plymouth-feed`
- `/etc/default/wolf-fi-plymouth`
- `/etc/init.d/wolf-fi-plymouth-status`
- `/etc/sv/wolf-fi-plymouth-status/run`
- `/etc/initramfs-tools/scripts/init-bottom/zz-wolf-fi-plymouth-status`

The package postinst selects the theme with `plymouth-set-default-theme wolf-fi`
and rebuilds the initramfs. The GRUB kernel cmdline already has `splash` on
Desktop/Summit/Lite/Netinstall entries; Server stays on text console.

# clover-plymouth

Original Plymouth theme and init status feeder for Clover GNU/Linux.

The theme contains only the Clover logo and uses text drawn by the Plymouth
script plugin. It does not include third-party logos or animation frames.

Features:

- Clover logo (`usr/share/plymouth/themes/clover/images/logo.png`) on a dark
  Coast of Emerald background.
- Text-drawn Clover progress indicator (`.`, `..`, `...`, `....`).
- `clover.script` displays a rolling status log with the active init name and
  its boot commands:
  - SysVinit: `sysvinit: running /etc/init.d/<service> start` (from
    `/etc/rcS.d` and `/etc/rc2.d`); Plymouth's own lsb hook also sends the
    `Starting ...` messages from `/etc/init.d/*`.
  - runit: `runit: supervising /etc/service` and
    `runit: sv status /etc/service/<service>` with the state from `sv status`.
- `clover-plymouth-feed` sends the messages with
  `plymouth update --status="<init>: <message>"`.
- SysVinit service `/etc/init.d/clover-plymouth-status` (rcS) and runit
  service `/etc/sv/clover-plymouth-status` start the feeder.
- initramfs script `/etc/initramfs-tools/scripts/init-bottom/zz-clover-plymouth-status`
  announces the selected init before switch_root.

Files:

- `/usr/share/plymouth/themes/clover/clover.plymouth`
- `/usr/share/plymouth/themes/clover/clover.script`
- `/usr/share/plymouth/themes/clover/images/logo.png`
- `/usr/lib/clover/clover-plymouth-feed`
- `/etc/default/clover-plymouth`
- `/etc/init.d/clover-plymouth-status`
- `/etc/sv/clover-plymouth-status/run`
- `/etc/initramfs-tools/scripts/init-bottom/zz-clover-plymouth-status`

The package postinst selects the theme with `plymouth-set-default-theme clover`
and rebuilds the initramfs. The GRUB kernel cmdline already has `splash` on
Desktop/Summit/Lite/Netinstall entries; Server stays on text console.

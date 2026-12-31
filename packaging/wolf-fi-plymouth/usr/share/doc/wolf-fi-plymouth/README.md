# wolf-fi-plymouth

Plymouth theme and init status feeder for Wolf-Fi OS.

The theme follows the Pop!_OS `pop-basic` theme (the `two-step` Plymouth
module: dark background, centered logo, progress bar and password dialog) with
the Wolf-Fi logo (`header-image.png`, made from `wolf-fi-v4-logo.png`).

Features:

- Wolf-Fi logo on a dark `#1b1b1b` background, like Pop!_OS `pop-basic`.
- `two-step` dialog, progress bar and password prompt using the Pop!_OS
  `pop-basic` assets (`lock.png`, `entry.png`, `progress_bar.png`, ...).
- `wolf-fi-plymouth-feed` sends the active init and its boot commands with
  `plymouth update --status="<init>: <message>"`:
  - SysVinit: `sysvinit: running /etc/init.d/<service> start` (from
    `/etc/rcS.d` and `/etc/rc2.d`); Plymouth's own lsb hook also sends the
    `Starting ...` messages from `/etc/init.d/*`.
  - runit: `runit: supervising /etc/service` and
    `runit: sv status /etc/service/<service>` with the state from `sv status`.
- SysVinit service `/etc/init.d/wolf-fi-plymouth-status` (rcS) and runit
  service `/etc/sv/wolf-fi-plymouth-status` start the feeder.
- initramfs script `/etc/initramfs-tools/scripts/init-bottom/zz-wolf-fi-plymouth-status`
  announces the selected init before switch_root.

Files:

- `/usr/share/plymouth/themes/wolf-fi/wolf-fi.plymouth`
- `/usr/share/plymouth/themes/wolf-fi/header-image.png`
- `/usr/share/plymouth/themes/wolf-fi/bgrt-fallback.png`
- `/usr/share/plymouth/themes/wolf-fi/{bullet,capslock,cursor,endcap,entry,lock,progress_bar,return}.png`
- `/usr/lib/wolf-fi/wolf-fi-plymouth-feed`
- `/etc/default/wolf-fi-plymouth`
- `/etc/init.d/wolf-fi-plymouth-status`
- `/etc/sv/wolf-fi-plymouth-status/run`
- `/etc/initramfs-tools/scripts/init-bottom/zz-wolf-fi-plymouth-status`

The theme needs the `two-step` Plymouth module from the `plymouth-themes`
package (the postinst selects the theme with `plymouth-set-default-theme wolf-fi`
and rebuilds the initramfs). The GRUB kernel cmdline already has `splash` on
Desktop/Summit/Lite/Netinstall entries; Server stays on text console.

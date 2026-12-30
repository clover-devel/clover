# Clover GNU/Linux GRUB2 theme

Default Clover boot theme.

- Layout and 9-slice selection/terminal assets are adapted from the EndeavourOS
  GRUB2 theme: https://github.com/EndeavourOS-archive/grub2-theme-endeavouros
  (GPL-3.0; the original license is kept in `LICENSE-endeavouros`).
- Clover customisation: Coast of Emerald wallpaper (`background.jpg`,
  1920x1080 baseline JPEG, GRUB-safe SOF0 4:2:0), Clover logo
  (`clover-logo.png`), `Clover GNU/Linux` branding, emerald `#35bfa4` accent
  and Zilla Slab PF2 fonts.
- The same directory is used on the installed system
  (`/boot/grub/themes/clover`) and on the live ISO
  (`/boot/grub/themes/clover`), so the boot menu is identical in both.

GRUB configuration lives in `/etc/default/grub.d/99-clover-branding.cfg`
(`GRUB_THEME=/boot/grub/themes/clover/theme.txt`).

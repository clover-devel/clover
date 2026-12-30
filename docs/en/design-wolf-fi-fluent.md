# Wolf-Fi Fluent: flagship look

**English** | [Português](../design-wolf-fi-fluent.md)

![Wolf-Fi Fluent preview](../images/wolf-fi-fluent-preview.png)

**Wolf-Fi Fluent** is the default look of the **KDE Plasma Desktop / Summit** flagship. It uses the Fluent themes by Vince Liuice with the **Wolf-Fi Breath** colours: Plasma and Kvantum styles from **Fluent-kde**, icons from **Fluent-icon-theme** and GTK themes from **Fluent-gtk-theme**. The accent is the Breath teal (`#35bfa4`), with the light and dark Breath surfaces.

The Fluent files are original upstream assets under the **GPL-3.0** licence. Wolf-Fi only renames the themes to `WolfFiFluent`, changes the colours to the Breath palette, selects the light and dark variants and removes parts that Wolf-Fi does not use. Credits, project links and the GPL-3.0 text are in `/usr/share/doc/wolf-fi-base-config/WOLF_FI-FLUENT-NOTICE` and `FLUENT-GPL-3.0.txt`.

## How to use it

Open **Sucuri > Appearance** and select **Wolf-Fi Fluent** or **Wolf-Fi Fluent Dark**. Or run:

```bash
wolf-fi-look fluent        # Light, with Wolf-Fi Breath colours
wolf-fi-look fluent-dark   # Dark, with Wolf-Fi Breath Dark colours
wolf-fi-themes apply-theme fluent
wolf-fi-themes apply-theme fluent-dark
```

The themes also appear in the KDE global theme picker as **Wolf-Fi Fluent** and **Wolf-Fi Fluent Dark**. Wolf-Fi Fluent is already the default (`/etc/skel/.config/kdeglobals`, `kwinrc`, GTK 2/3/4 and Kvantum, `/etc/xdg/kdeglobals` and `ksplashrc`). To return to the default, run `wolf-fi-look fluent` or `wolf-fi-look fluent-dark`; Wolf-Fi Light/Dark remains available with `wolf-fi-look light` or `wolf-fi-look dark`.

## What the theme includes

- **Colours:** `WolfFiFluent` and `WolfFiFluentDark`, using the same palette as `WolfFiBreath` and `WolfFiBreathDark`.
- **Plasma:** `WolfFiFluent` and `WolfFiFluentDark` styles built from Fluent-kde (teal variant) and recoloured to `#35bfa4`; global look-and-feel `org.wolf-fi.fluent.desktop` and `org.wolf-fi.fluent-dark.desktop`.
- **Kvantum:** `WolfFiFluent` and `WolfFiFluentDark` styles (`widgetStyle=kvantum`), with the `#35bfa4` highlight, Breath surfaces and Fluent rounded corners.
- **Icons:** `WolfFiFluent` and `WolfFiFluent-dark` themes built from Fluent-icon-theme and optimized: only `scalable` and `symbolic`, SVGs without editor metadata, embedded PNGs recompressed losslessly, zero broken links and about 9.6 MB of real data (4,201 + 2,339 SVGs, with symlink aliases). Folders and places use the `#35bfa4` teal; light symbolic icons use Breath text `#292f34` and dark ones `#ececec`, and the old Breeze blues become `#35bfa4`. The dark theme inherits the light scalable icons and replaces only the symbolic ones.
- **GTK 2/3/4:** `WolfFiFluent` and `WolfFiFluent-dark` themes compiled from Fluent-gtk-theme (teal variant) with the Breath palette, for Sucuri, Yogurt and every GTK app.
- **Default wallpaper:** **Coast of Emerald** (`system76-fractal-mountains.png`) in Plasma, GRUB 2 and SDDM. **Wolf-Fi Fluent** (`wolf-fi-fluent.jpg`), from the Fluent-kde teal background, stays in the common KDE picker.
- **Window decoration (Aurorae):** `WolfFiFluent` and `WolfFiFluentDark` in `/usr/share/aurorae/themes`, from Fluent-kde, with the Breath surfaces (`#fcfcfc`/`#f7f7f7` light, `#2a2e32`/`#232629` dark), `#292f34`/`#ececec` text, close button in the Breath colours (`#e74c3c`/`#e06c75`) and the `#35bfa4` accent on tabs. `wolf-fi-look fluent|fluent-dark` switches the decoration to Aurorae; Wolf-Fi Light/Dark and Breeze keep Breeze.

Kvantum apps that were open before the switch may need to be reopened to show the new style. `wolf-fi-look` applies the scheme, Plasma style, Aurorae decoration, icons, Kvantum and GTK live; `wolf_fi_theme.py` updates GTK 2/3/4, XSETTINGS, Trinity, OpenBox, Polybar, Rofi, Dunst and Conky.

## BigLinux layouts

**Wolf-Fi Themes** includes the five BigLinux layouts built only with standard Plasma 6 applets, without BigLinux extensions or plugins (`org.biglinux.*`, `luisbocanegra.*`, `org.kde.windowtitle` or `org.kde.windowbuttons`):

| Layout | Panels and standard applets |
|---|---|
| **Classic** | Fixed 40 px bottom panel with Kicker, minimize all, task list, show desktop, tray and clock. |
| **Modern** | Floating centered 40 px bottom bar (144 to 1280 px) with Kickoff, icontasks, tray, clock and show desktop. |
| **Next-G** | 27 px top bar (show desktop, appmenu, tray and clock) and floating 56 px bottom dock that dodges windows (Kickoff, show desktop, icontasks, lock/logout). |
| **Vanilla** | Full-width floating 44 px bottom panel with Kickoff, icontasks, spacer, tray, clock and show desktop. |
| **K-Unity** | 32 px top bar with appmenu, tray and clock, plus a 40 px vertical left panel with Kickoff, icontasks, trash and spacer. |

Apply with `wolf-fi-themes apply-layout <classic|modern|next-g|vanilla|k-unity>`; the `nextg` and `kunity` aliases also work. On Plasma 6 the script rebuilds the panels on every screen; on Trinity Desktop (TDE) it adjusts kicker. The layout does not change the theme or the wallpaper. With **Wolf-Fi Fluent** active, the layout previews in Wolf-Fi Themes use the Fluent palette (`#35bfa4` teal and Breath surfaces), and the theme stays applied after switching layouts.

## Main files

- `packaging/wolf-fi-base-config/usr/share/color-schemes/WolfFiFluent*.colors`
- `packaging/wolf-fi-base-config/usr/share/plasma/desktoptheme/WolfFiFluent*`
- `packaging/wolf-fi-base-config/usr/share/plasma/look-and-feel/org.wolf-fi.fluent*.desktop`
- `packaging/wolf-fi-base-config/usr/share/aurorae/themes/WolfFiFluent*`
- `packaging/wolf-fi-base-config/usr/share/Kvantum/WolfFiFluent*`
- `packaging/wolf-fi-base-config/usr/share/icons/WolfFiFluent*`
- `packaging/wolf-fi-base-config/usr/share/themes/WolfFiFluent*`
- `packaging/wolf-fi-base-config/usr/share/backgrounds/wolf-fi/wolf-fi-fluent.jpg`
- `packaging/wolf-fi-base-config/usr/share/wallpapers/WolfFi-fluent`
- `packaging/wolf-fi-base-config/usr/share/doc/wolf-fi-base-config/WOLF_FI-FLUENT-NOTICE`

The `qt-style-kvantum` package is in `config/packages.list` for the Desktop/Summit ISO. The preview at `docs/images/wolf-fi-fluent-preview.png` comes from Fluent-kde.

## Source and licence

- Fluent-kde: https://github.com/vinceliuice/Fluent-kde
- Fluent-icon-theme: https://github.com/vinceliuice/Fluent-icon-theme
- Fluent-gtk-theme: https://github.com/vinceliuice/Fluent-gtk-theme

All three projects are by Vince Liuice and contributors, under the GNU GPL v3.

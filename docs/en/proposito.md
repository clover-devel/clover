# Purpose and philosophy

[Português](../proposito.md) | **English**

Clover GNU/Linux is a Linux distribution for anyone. It is easy to test, install and configure. It has its own identity and lets you choose how the system boots.

The base is Devuan Excalibur (Debian 13 without systemd). Clover does not replace the base: security updates, kernels, KDE Plasma 6 and PipeWire still come from Devuan and Debian. Firefox Stable comes from Mozilla's official APT repository, configured with signature verification and pinning; Clover also provides its own signed repository for project packages.

## Project ideas

1. **You choose the init.** SysVinit is the default. runit is one command away with `clover-init`. The normal GRUB entry always boots SysVinit, so choosing another init never leaves the system unbootable. systemd is never required.
2. **Nothing breaks the base.** Only official Devuan sources and the signed Clover repository are used. No mixing with `testing` or `sid`, no `curl | sh`, no unsigned repository.
3. **Everything goes through APT.** Clover changes are local `.deb` packages registered by dpkg. The only file that can conflict is `/etc/os-release`, and it is handled with `dpkg-divert`. Nothing is overwritten without registration.
4. **Easy for everyone.** Most tasks are in Sucuri with simple text and large buttons. Clover Breath and Breeze themes (light and dark) switch live without leaving the session. Tools use Python and GTK 3 with the native theme and always show the command before running.
5. **Hardware support.** Firmware and drivers (NVIDIA, Broadcom, Mesa/Vulkan, printers, Bluetooth, scanners, laptop batteries) install when needed from Sucuri.
6. **Light and without tracking.** KDE Plasma 6 without unrequested extras: Clover Breath theme (based on Manjaro Breath), SDDM Breeze, no PIM suite, no snap and no telemetry. Flatpak and the system-wide Flathub remote are ready to use, with no Flatpak apps preinstalled. For 2–4 GB PCs, installed systems use LZ4 zswap backed by disk swap and create a swapfile of up to 4 GiB sized to RAM and available disk space only when needed; the live ISO keeps zram without double compression. Baloo is disabled, with old-graphics drivers and MacBook keyboard/touchpad modules in the initramfs.
7. **Update without reinstalling.** `clover-migrate` moves an existing installation to the current version: updates packages, ensures the signed repository and syncs the desktop without deleting files or preferences.
8. **Works for any country and language.** Defaults are neutral (English, US keyboard, UTC); language, keyboard and timezone are chosen in the installer or Settings. Tools speak neutral English and Brazilian Portuguese (pt-BR). Sucuri offers **Work and documents** (LibreOffice, Word-compatible fonts, HomeBank, KeePassXC, PDF Arranger, qpdf, OCRmyPDF, Tesseract, Simple Scan and Poppler) for any country without locking the system to one place. Apps Debian does not ship, such as ONLYOFFICE and Zoom, install from Flathub in one click without third-party websites.

## What Clover is not

- It is not a Debian fork. Packages still come from Devuan and Debian.
- It is not a rolling release. It follows stable Excalibur and backports (priority 100, opt-in).
- It does not force an init or snap. Flatpak and Flathub are included, but no Flatpak apps are preinstalled.
- The private repository signing key never lives in git. It is stored as a GitHub Actions secret.

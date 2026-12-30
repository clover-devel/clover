# Wolf-Fi Pop Dark — tema KDE Plasma 6

Tema escuro, limpo e consistente inspirado no **Pop!_OS 22.04**, adaptado ao
KDE Plasma 6 + SysVinit do Wolf-Fi OS. Substitui integralmente os temas
Clover Fluent / Clover Breath.

## Paleta

| Papel | Cor |
|---|---|
| Fundo base | `#191d26` |
| Superfície | `#222732` |
| Superfície elevada | `#2c3340` |
| Borda | `#3a4354` |
| Texto primário | `#f2f5f8` |
| Texto secundário | `#a7b1c0` |
| Acento (Pop cyan) | `#48b9c7` |
| Acento secundário | `#2f80ed` |
| Seleção | `#48b9c7` com texto `#10151c` |

## Componentes empacotados em `wolf-fi-base-config`

- `usr/share/color-schemes/WolfFiPopDark.colors`
- `usr/share/plasma/desktoptheme/WolfFiPopDark/` + `metadata.json`
- `usr/share/plasma/look-and-feel/org.wolf-fi.pop-dark.desktop/`
- `usr/share/aurorae/themes/WolfFiPopDark/` (decoração de janelas)
- `usr/share/Kvantum/WolfFiPopDark/` (estilo Qt/Kvantum)
- `usr/share/themes/WolfFiPopDark/` (GTK 3 / GTK 4 / GTK 2)
- `usr/share/icons/WolfFiPopDark/index.theme` (herda `breeze-dark`)

## Produtividade (estilo Pop!_OS)

- Auto-tiling no KWin via script `kwin-autotiling` (`kwinrc` em `/etc/skel/.config/`),
  ativado por padrão na sessão Plasma X11; `Meta/Super + Y` liga/desliga.
- `Super` abre o launcher centralizado (KRunner / Application Launcher).
- `Super + ←/→/↑/↓` move/redimensiona a janela para metades/quadrantes.
- `Super + Enter` maximiza, `Super + Shift + ←/→` troca de área de trabalho,
  `Super + Tab` alterna janelas, `Super + Q` fecha janela.
- Zero telemetria, zero `systemd`, zero `snapd`.

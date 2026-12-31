<div align="center">

<img src="https://raw.githubusercontent.com/wolf-fi-os-maintainers/wolf-fi/main/wolf-fi-logo-v3.png" alt="Wolf-Fi OS" width="120" height="120">

# Wolf-Fi OS

**Uma distro GNU/Linux leve, estável e livre do systemd, feita para durar no seu computador.**

[![Base](https://img.shields.io/badge/base-Devuan%20Excalibur-2f7d3a)](https://www.devuan.org/)
[![Init](https://img.shields.io/badge/init-SysVinit%20(runit%20opcional)-1f6f9e)](https://github.com/wolf-fi-os-maintainers/wolf-fi)
[![Desktop](https://img.shields.io/badge/desktop-KDE%20Plasma%206%20(X11)-1d99f3)](https://github.com/wolf-fi-os-maintainers/wolf-fi)
[![Pacotes](https://img.shields.io/badge/pacotes-APT%20assinado-35bfa4)](https://wolf-fi-os-maintainers.github.io/wolf-fi/debian)

[Site oficial](https://wolf-fi-os-maintainers.github.io/site/) ·
[Repositório APT](https://wolf-fi-os-maintainers.github.io/wolf-fi/debian) ·
[Downloads](https://github.com/wolf-fi-os-maintainers/wolf-fi/releases) ·
[Documentação](https://github.com/wolf-fi-os-maintainers/wolf-fi/tree/main/docs) ·
[Versões](https://github.com/wolf-fi-os-maintainers/wolf-fi/blob/main/docs/versoes.md)

</div>

## Propósito

O Wolf-Fi existe para quem quer usar o computador no dia a dia sem brigar com o sistema. Ele parte do **Devuan Excalibur estável** (base Debian 13, sem `systemd`) e entrega uma experiência pronta: **KDE Plasma 6 em X11**, **SysVinit** (com `runit` opcional), `apt` e os repositórios do Devuan a funcionar como esperado, sem `snap`, sem telemetria e sem pacotes que ninguém pediu.

A ideia não é reescrever o Linux nem inventar modas: é montar uma base **limpa, previsível e auditável**, com as ferramentas práticas que costumam faltar na primeira hora, e que roda bem em PCs de 10 a 15 anos, notebooks modestos e máquinas atuais.

## Objetivo

- **Facilitar o uso diário:** Sucuri com módulos de sistema, atualizações, repositórios, rede, usuários, backups, drivers e ajustes; **Yogurt** (CLI + GUI) como gerenciador de pacotes APT, `.deb` locais, Flatpak e AppImage.
- **Manter atualização segura:** repositório APT próprio, **assinado**, com `Acquire-By-Hash`, pin 600 e proteção contra mistura com `testing`/`sid`; ISOs públicas nas releases.
- **Preservar a liberdade de init:** SysVinit por padrão; trocar de init nunca deixa o sistema sem boot.
- **Ser acessível e internacional:** texto simples, atalhos de teclado, nomes acessíveis (ATK), interface em inglês neutro e português (pt-BR), padrões neutros de idioma, teclado e fuso horário.
- **Crescer sem quebrar:** mudanças pequenas, modulares e empacotadas como `.deb`; migração de instalações existentes sem reinstalar.

## O que mantemos

| Repositório | O que é | Onde |
|---|---|---|
| **`wolf-fi-os-maintainers/wolf-fi`** | Distro, código-fonte, empacotamento `.deb`, scripts de build das ISOs, documentação e releases (Desktop, Summit, Server e Netinstall). A branch `gh-pages` publica o **repositório APT assinado** e a página de pacotes (`apt.html`). | [github.com/wolf-fi-os-maintainers/wolf-fi](https://github.com/wolf-fi-os-maintainers/wolf-fi) |
| **`wolf-fi-os-maintainers/site`** | Site oficial da distro, em **repositório separado**, publicado pelo GitHub Pages com workflow próprio | [Site](https://wolf-fi-os-maintainers.github.io/site/) · [Repositório](https://github.com/wolf-fi-os-maintainers/site) |
| **`wolf-fi-os-maintainers/.github`** | Perfil da organização (este texto) | [github.com/wolf-fi-os-maintainers/.github](https://github.com/wolf-fi-os-maintainers/.github) |

### No repositório principal

- **Sistema base (`wolf-fi-base-config`):** identidade, tema Breeze com as cores do Pop!_OS, ícones Breeze com a logo do Wolf-Fi (v3), splash, SDDM Breeze, wallpapers, `sysctl`, `zram` e scripts de sessão.
- **Ferramentas (`wolf-fi-magic`):** `central-wolf-fi`, `wolf-fi-doctor`, `wolf-fi-help`, `wolf-fi-migrate`, `wolf-fi-rescue`, `wolf-fi-install`, `wolf-fi-services`, `wolf-fi-update` e utilitários de desktop.
- **Gerenciador de pacotes (`yogurt`):** CLI e GUI GTK 3 com busca no APT (literal), ícones reais dos apps, aba de atualizações, instalação de `.deb` local e backends opcionais Flatpak/Homebrew/AM.
- **Metapacotes:** `wolf-fi-desktop`, `wolf-fi-devel`, `wolf-fi-design`, `wolf-fi-extras`, `wolf-fi-gaming` (`wolf-fi-gaming apply`: MangoHud, GameMode, grupos de entrada/vídeo, `vm.max_map_count`), `wolf-fi-multimedia`, `wolf-fi-rescue` e editores (`wolf-fi-vscode`, `wolf-fi-vscodium`).
- **Gaming e produtividade:** MangoHud, GameMode, GOverlay, vkBasalt, Vulkan/Mesa, Wine/Winetricks e ajustes de sistema sem systemd; LibreOffice, KeePassXC, OCR e backup (`wolf-fi-backup`) para o trabalho.
- **Repositório APT:** `wolf-fi-repo` + `wolf-fi-archive-keyring` + `wolf-fi-apt-guard`; rebuilds upstream com patches `+wolf-fiN`.
- **ISOs e releases:** Desktop (`wolf-fi-amd64.iso`), Summit (`wolf-fi-summit-amd64.iso`, kernel LTS), Server (`wolf-fi-server-amd64.iso`) e Netinstall (`wolf-fi-netinstall-amd64.iso`).
- **Site e documentação:** fonte do site em `site/`, publicada no repositório separado; manuais em `docs/`.

### O que não está no escopo

- Não somos um fork do Debian: os pacotes continuam vindo do Devuan e do Debian.
- Não é rolling release: seguimos o Excalibur estável e os backports são opt-in (prioridade 100).
- Sem `systemd`, sem `snap`, sem repositórios não assinados e sem `curl | sh`.
- A chave privada que assina o repositório **nunca** fica no git: fica nos segredos do GitHub Actions.

## Usar o repositório APT

```bash
sudo install -m 0644 wolf-fi-archive-keyring.gpg /usr/share/keyrings/
echo "deb [signed-by=/usr/share/keyrings/wolf-fi-archive-keyring.gpg] https://wolf-fi-os-maintainers.github.io/wolf-fi/debian excalibur main" \
  | sudo tee /etc/apt/sources.list.d/wolf-fi.list
sudo apt update
```

Ou instale `wolf-fi-archive-keyring`, `wolf-fi-repo` e `wolf-fi-apt-guard` no sistema.

## Participar

- Encontrou um problema? Abra uma [issue](https://github.com/wolf-fi-os-maintainers/wolf-fi/issues).
- Quer contribuir? Leia a [documentação](https://github.com/wolf-fi-os-maintainers/wolf-fi/tree/main/docs), faça um fork e envie um pull request pequeno e temático.
- Mantido por **floatingskies** e contribuidores da comunidade Wolf-Fi.

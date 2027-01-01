# Perfis para cada uso

**Português** | [English](en/clover-for-everyone.md)

O Clover tem perfis com conjuntos de pacotes para usos diferentes. A ideia é
simples: em vez de instalar tudo e apagar depois, você escolhe um perfil. Se
ele não fizer o que diz aqui, isso é bug nosso, não um teste de adivinhação.

## Perfis

No Desktop e no Summit (LTS), abra **Sucuri > Clover For Everyone** ou rode `clover-profile`:

| Perfil | Para quem | O que instala |
|---|---|---|
| `student` | Estudante | LibreOffice, Zotero, Anki, fontes de tipografia, PDF/OCR, Git, Python e ferramentas de programação |
| `developer` | Desenvolvedor | `clover-devel`, Podman rootless, buildah, skopeo, compose e wrappers `docker`/`docker-compose` configurados para SysVinit sem systemd; use `clover-dev shell` em qualquer projeto e `clover-dev setup docker` se preferir Docker |
| `office` | Escritório | LibreOffice com fontes compatíveis com Word, HomeBank, KeePassXC, PDF Arranger, OCRmyPDF, Tesseract e Simple Scan |
| `musician` | Produtor musical | Ardour, Audacity, Hydrogen, QjackCtl, JACK, PipeWire JACK, plugins LV2 (LSP e Calf) e permissões de tempo real |
| `gamer` | Jogador | `clover-gaming`, Wine, Winetricks, GameMode, Mesa Vulkan/OpenGL, ferramentas Vulkan, suporte a controles, MangoHud padrão e ajustes nativos SysVinit (`vm.max_map_count`, limites de descritores e grupos input/video/render) |
| `infra` | Infraestrutura e redes | nmap, tcpdump, Wireshark, sshfs, net-tools, dnsutils, ethtool, tmux e os helpers do Clover Server |

```bash
clover-profile --list            # lista os perfis
clover-profile --dry-run gamer   # mostra o comando exato, sem instalar
sudo clover-profile apply gamer  # instala o perfil
```

O perfil filtra os pacotes que não existem no repositório atual e avisa. Nada é instalado sem mostrar o comando antes. Depois de instalar, saia e entre de novo na sessão para os grupos novos (`audio`, `input`, `video`, `render`, `docker`) valerem. O perfil `developer` já deixa o Podman rootless e os wrappers `docker`/`docker-compose` prontos; para trocar para Docker, rode `sudo clover-dev setup docker` (ele remove o Podman para manter apenas um motor).

## Edições mantidas

| Edição | ISO | Para quem |
|---|---|---|
| **Clover GNU/Linux** (Desktop) | `clover-amd64.iso` | Dia a dia no KDE Plasma 6: escritório, estudo, jogos, multimédia e desenvolvimento |
| **Clover Summit** | `clover-summit-amd64.iso` | Máquinas de trabalho, escolas e ambientes corporativos que querem o kernel LTS e atualizações conservadoras |

## O que todas as edições têm em comum

- Base **Devuan Excalibur** (sem `systemd`), KDE Plasma e SDDM. Desktop usa SysVinit por padrão; Summit usa OpenRC sobre SysVinit. O runit continua opcional pelo `clover-init`.
- Repositório APT do Clover assinado, com pin 600, e backports opt-in (prioridade 100) só no Desktop.
- Instalador Calamares (BIOS e UEFI). Ao terminar a instalação, o Calamares e o `clover-install` são removidos do sistema instalado.
- Flat Remix Green Light como padrão, com variantes Dark/Darkest, decoração Aurorae Flat Remix e widgets Breeze; Clover Fluent continua disponível como alternativa.
- Sem telemetria e sem snap. Flatpak e Flathub já vêm prontos, sem apps Flatpak pré-instalados.

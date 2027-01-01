# Propósito e filosofia

**Português** | [English](en/proposito.md)

O Clover é uma distro baseada no Devuan, feita por um programador falido que
teima em manter o `systemd` longe e por um cara que quer vender hardware
recondicionado. Não é produto de uma equipe enorme nem tem verba de marketing.
A proposta é fazer o computador continuar útil, sem vender milagre.

A base é o Devuan Excalibur (Debian 13 sem systemd). O Clover não troca a
base: atualizações de segurança, kernels, KDE Plasma 6 e PipeWire continuam
vindo do Devuan e do Debian. O Firefox Stable vem do repositório APT oficial
da Mozilla, configurado com assinatura e pinning; o Clover também acrescenta
seu repositório próprio assinado para os pacotes do projeto. O resto desta
página explica o que existe hoje, não o que seria bonito prometer.

## Ideias do projeto

1. **Você escolhe o init.** SysVinit é o padrão. O runit fica a um comando de distância com `clover-init`. A entrada normal do GRUB sempre inicia o SysVinit, então escolher outro init nunca deixa o sistema sem boot. O systemd não é necessário em nenhum momento.
2. **Nada quebra a base.** Só entram fontes oficiais (Devuan) e o repositório assinado do Clover. Não há mistura com `testing` ou `sid`, nem `curl | sh`, nem repositório sem assinatura.
3. **Tudo passa pelo APT.** As mudanças do Clover são pacotes `.deb` locais, registrados pelo dpkg. O único arquivo que gera conflito é `/etc/os-release`, e ele é trocado com `dpkg-divert`. Nada é sobrescrito sem registro.
4. **Fácil para todo mundo.** A maior parte das tarefas está na Sucuri, com texto simples e botões grandes. Os temas Clover Breath e Breeze (claro e escuro) trocam na hora, sem sair da sessão. As ferramentas usam Python e GTK 3 com o tema nativo, e sempre mostram o comando antes de executar.
5. **Suporte a hardware.** Firmware e drivers (NVIDIA, Broadcom, Mesa/Vulkan, impressoras, Bluetooth, scanners, bateria de notebook) são instalados quando você precisa, pela Sucuri.
6. **Leve e sem rastreamento.** KDE Plasma 6 sem pacotes extras que ninguém pediu: tema Clover Breath (base Manjaro Breath) e SDDM Breeze, sem o conjunto PIM, sem snap e sem telemetria. Flatpak e o remoto de sistema Flathub já vêm prontos, sem aplicativos Flatpak pré-instalados. Para PCs de 2–4 GB, o sistema instalado usa zswap LZ4 com swap em disco e cria um swapfile de até 4 GiB dimensionado à RAM e ao espaço livre; a ISO live mantém zram sem compressão dupla. Baloo fica desligado, com drivers para placas antigas e módulos de teclado e touchpad de MacBook no initramfs.
7. **Atualizar sem reinstalar.** O `clover-migrate` leva uma instalação existente à versão atual: atualiza os pacotes, garante o repositório assinado e sincroniza o desktop sem apagar arquivos nem preferências.
8. **Serve para qualquer país e idioma.** O padrão é neutro (inglês, teclado US e UTC); o idioma, o teclado e o fuso horário são escolhidos no instalador ou nas Configurações. As ferramentas falam inglês neutro e português (pt-BR). A Sucuri oferece **Work and documents** (LibreOffice, fontes compatíveis com Word, HomeBank, KeePassXC, PDF Arranger, qpdf, OCRmyPDF, Tesseract, Simple Scan e Poppler) para qualquer país, sem prender o sistema a um só lugar. Os aplicativos que o Debian não traz, como ONLYOFFICE e Zoom, entram pelo Flathub com um clique, sem depender de site de terceiros.

## O que o Clover não é

- Não é um fork do Debian. Os pacotes continuam vindo do Devuan e do Debian.
- Não é uma distribuição rolling release. Ele segue o Excalibur estável e os backports (prioridade 100, só se você quiser).
- Não obriga usar um init nem snap. Flatpak e Flathub vêm incluídos, mas nenhum app Flatpak é pré-instalado.
- A chave privada que assina o repositório nunca fica no git. Ela está guardada como secret do GitHub Actions.

# Clover Summit

**Português** | [English](en/lts.md)

O **Clover Summit** é a edição de longo prazo para máquinas de trabalho,
escolas, laboratórios e ambientes corporativos. "Longo prazo" não quer dizer
imortal: quer dizer atualizações mais conservadoras e uma janela de suporte
definida, sem exigir reinstalação a cada novidade.

ISO: `clover-summit-amd64.iso` (híbrida BIOS + UEFI, live e instalador).

## Diferenças em relação ao Clover GNU/Linux (Desktop)

- **Kernel LTS apenas:** usa o kernel LTS do Devuan estável (6.12 no Excalibur). Não instala o kernel atual dos backports.
- **Atualizações conservadoras:** backports continuam com prioridade 100 (opt-in). Nada dos backports entra sozinho.
- **Mesmo desktop Clover:** KDE Plasma 6 (X11), Flat Remix Green com Plasma/widgets Breeze e Aurorae Flat Remix, Firefox Stable, loja Discover, Sucuri, Yogurt e Clover For Everyone.
- **LibreOffice Fresh pré-instalado:** Writer, Calc, Impress, Draw, GTK 3, idioma pt-BR e fontes compatíveis com Word (Carlito, Caladea e Liberation).
- **Identidade própria:** o pacote `clover-summit-release` identifica o sistema como `Clover Summit 26.12.40` em `os-release`, `lsb-release`, `issue`, `motd`, GRUB e `/etc/clover-release`. O arquivo `/etc/clover/edition` contém `summit`; a identidade é reaplicada em cada atualização de pacote e conflita com as releases Desktop e Server.

As duas edições usam Devuan Excalibur, KDE Plasma 6, Calamares, repositório assinado e não incluem telemetria. No Summit, OpenRC gerencia os serviços, enquanto SysVinit continua como PID 1.

## Janela de suporte LTS

- A série **Summit 26.12** é o LTS atual, com suporte até **27.06**, quando entra o próximo LTS (**27.06.0**, junho de 2027).
- A série **26.12** é o LTS ativo: o Summit recebe o hotpatch **26.12.40** (tag `v26.12.40`, branch `main`, componente APT `main`) e continua recebendo correções e atualizações de segurança até 27.06.
- A série regular **27.01** está em **27.01.9~alfa** (tag `27.01.9-alfa`) na branch `alfa-27.01` e no componente APT `alfa`, para o Desktop. O script `clover-upgrade-27.01` troca a fonte do Desktop para `excalibur main alfa` e não altera o Summit LTS; o plano fica em [`roadmap-27.01.md`](roadmap-27.01.md).
- O Summit preserva kernel LTS, backports com prioridade 100 (opt-in), AppArmor habilitado, firewall UFW endurecido e os helpers enterprise com OpenRC; o runit permanece uma opção no Initmanager.

## Build

```bash
make build-summit
bash scripts/verify-repo.sh --iso dist/clover-summit-amd64.iso
```

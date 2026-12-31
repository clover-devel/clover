# Wolf-Fi Summit

**Português** | [English](en/lts.md)

O **Wolf-Fi Summit** é a edição de longo prazo do Wolf-Fi para máquinas de trabalho, escolas, laboratórios e ambientes corporativos.

ISO: `wolf-fi-summit-amd64.iso` (híbrida BIOS + UEFI, live e instalador).

## Diferenças em relação ao Wolf-Fi OS (Desktop)

- **Kernel LTS apenas:** usa o kernel LTS do Devuan estável (6.12 no Excalibur). Não instala o kernel atual dos backports.
- **Atualizações conservadoras:** backports continuam com prioridade 100 (opt-in). Nada dos backports entra sozinho.
- **Mesmo desktop Wolf-Fi:** KDE Plasma 6 (X11), tema Wolf-Fi Fluent, ícones WolfFiFluent/breeze coloridos, loja Discover, Sucuri, Yogurt e Wolf-Fi For Everyone.
- **LibreOffice Fresh pré-instalado:** Writer, Calc, Impress, Draw, GTK 3, idioma pt-BR e fontes compatíveis com Word (Carlito, Caladea e Liberation).
- **Identidade própria:** o pacote `wolf-fi-summit-release` identifica o sistema como `Wolf-Fi Summit 26.12.40` em `os-release`, `lsb-release`, `issue`, `motd`, GRUB e `/etc/wolf-fi-release`. O arquivo `/etc/wolf-fi/edition` contém `summit`; a identidade é reaplicada em cada atualização de pacote e conflita com as releases Desktop e Server.

Tudo o que vale para o Desktop (instalador Calamares que se remove ao final, SysVinit, repositório assinado, sem telemetria) vale para o Summit.

## Janela de suporte LTS

- A série **Summit 26.12** é o LTS atual, com suporte até **27.06**, quando entra o próximo LTS (**27.06.0**, junho de 2027).
- A série **26.12** é o LTS ativo: o Summit recebe o hotpatch **26.12.40** (tag `v26.12.40`, branch `main`, componente APT `main`) e continua recebendo correções e atualizações de segurança até 27.06.
- A série regular **27.01** está em **27.01.10~alfa** (tag `27.01.9-alfa`) na branch `alfa-27.01` e no componente APT `alfa`, só para Desktop e Lite. O script `wolf-fi-upgrade-27.01` troca a fonte do Desktop/Lite para `excalibur main alfa` e não altera o Summit LTS; o plano fica em [`roadmap-27.01.md`](roadmap-27.01.md).
- O Summit preserva kernel LTS, backports com prioridade 100 (opt-in), AppArmor habilitado, firewall UFW endurecido e os helpers enterprise com SysVinit (runit opcional).

## Build

```bash
make build-summit
bash scripts/verify-repo.sh --iso dist/wolf-fi-summit-amd64.iso
```

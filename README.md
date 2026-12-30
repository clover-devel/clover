# Clover GNU/Linux

**Português** | [English](README.en.md)

Clover é uma distribuição Linux feita para o uso diário: simples, leve e sem `systemd`. A base é o Devuan estável (Debian sem systemd), com KDE Plasma 6 no desktop e SysVinit em todas as edições.

A ideia é ter um sistema que funciona quando você precisa, sem surpresas. Sério no que importa, divertido no resto, e com o controle nas suas mãos.

## Edições

| Edição | Para quem |
|---|---|
| **Desktop** · `clover-amd64.iso` | Dia a dia com KDE Plasma 6, tema Clover Fluent e papel de parede Coast of Emerald |
| **Summit (LTS)** · `clover-summit-amd64.iso` | Trabalho e estudo: kernel LTS e atualizações tranquilas |
| **Lite Trinity / Lite OpenBox** | Máquinas leves, com Trinity (TDM) ou OpenBox (LightDM) e o visual Clover |
| **Server** · `clover-server-amd64.iso` | Servidores e homelab, sem interface gráfica |

Todas as ISOs são offline: instalam sem internet e sem `netinstall`.

## O que valorizamos

- **Clareza:** cada ação mostra o comando antes de executar e deixa registro em `/var/log/clover/`.
- **Controle:** SysVinit por padrão; `runit` é opcional e nunca obrigatório.
- **Continuidade:** `apt` e os repositórios do Devuan funcionam como você já conhece.
- **Segurança:** repositório APT assinado, diagnósticos com `clover-doctor` e ferramentas de recuperação.
- **Bom humor:** um sistema pode ser confiável sem parecer uma prova de certificação.

## Começar

- [Documentação em português](docs/README.md)
- [Documentation in English](docs/en/README.md)
- [Como contribuir](docs/contribuindo.md)
- [Baixar as ISOs](https://github.com/clover-devel/clover/releases)
- Site: https://clover-devel.github.io/site/
- Repositório APT: https://clover-devel.github.io/clover/debian

**Versão atual:** `26.12.40` (Summit LTS, branch `main`) · **Alpha:** `27.01.7~alfa` (branch `alfa-27.01`, tag `27.01.7-alfa`).

## Equipe

- **floatingskies** — fundador e desenvolvedor principal
- **Gugamineyt13** — cofundador e testador
- **Narayanls** — testador
- **Casual Knowledge Group** — divulgação e comunidade no [Fluxer](https://fluxer.gg/EFkj5lJ9)

Veja [Equipe e créditos](docs/creditos.md).

Clover GNU/Linux — feito com café, paciência e software livre.

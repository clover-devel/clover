# Clover GNU/Linux

**Português** | [English](README.en.md)

Clover é uma distribuição Linux para o uso diário, baseada no Devuan Excalibur e sem `systemd`. As duas edições oficiais usam KDE Plasma 6: Desktop com SysVinit e Summit com OpenRC para serviços (SysVinit continua como PID 1).

A ideia é ter um sistema que funciona quando você precisa, sem surpresas. Sério no que importa, divertido no resto, e com o controle nas suas mãos.

## Edições

| Edição | Para quem |
|---|---|
| **Desktop** · `clover-amd64.iso` | Dia a dia com KDE Plasma 6, Flat Remix Green e papel de parede Coast of Emerald |
| **Summit (LTS)** · `clover-summit-amd64.iso` | Trabalho e estudo: Flat Remix Green, kernel LTS e atualizações tranquilas |
| **Infra** · ferramentas opcionais | Administra serviços, SSH, firewall e homelab; não é uma edição/ISO |

Todas as ISOs são offline: instalam sem internet e sem `netinstall`.

## O que valorizamos

- **Clareza:** cada ação mostra o comando antes de executar e deixa registro em `/var/log/clover/`.
- **Controle:** SysVinit no Desktop, OpenRC no Summit e `runit` opcional pelo Initmanager.
- **Continuidade:** `apt` e os repositórios do Devuan funcionam como você já conhece.
- **Segurança:** repositório APT assinado, diagnósticos com `clover-doctor` e ferramentas de recuperação.
- **Bom humor:** um sistema pode ser confiável sem parecer uma prova de certificação.

## Começar

- [Documentação em português](docs/README.md)
- [Documentation in English](docs/en/README.md)
- [Como contribuir](docs/contribuindo.md)
- [Manifesto Clover](docs/manifesto-clover.md)
- [Código de Conduta](CODE_OF_CONDUCT.md)
- [Baixar as ISOs](https://github.com/clover-devel/clover/releases)
- Site: https://clover-devel.github.io/site/
- Repositório APT: https://clover-devel.github.io/clover/debian

**Versão atual:** `26.12.40` (Summit LTS, branch `main`) · **Alpha:** `27.01.9~alfa` (branch `alfa-27.01`, tag `27.01.9-alfa`).

## Equipe

- **floatingskies** — fundador e desenvolvedor principal
- **Gugamineyt13** — cofundador e testador
- **Casual Knowledge Group** — divulgação e comunidade no [Fluxer](https://fluxer.gg/EFkj5lJ9)

Veja [Equipe e créditos](docs/creditos.md).

Clover GNU/Linux — feito com café, paciência e software livre.

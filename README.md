# Wolf-Fi OS

**Português** | [English](README.en.md)

Wolf-Fi é uma distribuição Linux feita para o uso diário: simples, leve e sem `systemd`. A base é o Devuan estável (Debian sem systemd), com KDE Plasma 6 no desktop e SysVinit em todas as edições.

A ideia é ter um sistema que funciona quando você precisa, sem surpresas. Sério no que importa, divertido no resto, e com o controle nas suas mãos.

## Edições

| Edição | Para quem |
|---|---|
| **Desktop** · `wolf-fi-amd64.iso` | Dia a dia com KDE Plasma 6 e o visual Wolf-Fi Pop (base Breeze + paleta Pop!_OS) |
| **Summit (LTS)** · `wolf-fi-summit-amd64.iso` | Trabalho e estudo: kernel LTS e atualizações tranquilas |
| **Netinstall** · `wolf-fi-netinstall-amd64.iso` | Base mínima com seleção de drivers, edição e metapacotes no Calamares |
| **Server** · `wolf-fi-server-amd64.iso` | Servidores e homelab, sem interface gráfica |

As ISOs Desktop, Summit e Server são offline: instalam sem internet. O Netinstall baixa o que você escolher.

## O que valorizamos

- **Clareza:** cada ação mostra o comando antes de executar e deixa registro em `/var/log/wolf-fi/`.
- **Controle:** SysVinit por padrão; `runit` é opcional e nunca obrigatório.
- **Continuidade:** `apt` e os repositórios do Devuan funcionam como você já conhece.
- **Segurança:** repositório APT assinado, diagnósticos com `wolf-fi-doctor` e ferramentas de recuperação.
- **Bom humor:** um sistema pode ser confiável sem parecer uma prova de certificação.

## Vindo do Clover

Está no Clover? Veja como trocar para o Wolf-Fi sem reinstalar o sistema:
[Como migrar do Clover para o Wolf-Fi OS](docs/migrar-do-clover.md).

O comando é `sudo wolf-fi-migrate-from-clover`. Ele guarda um backup em
`/var/backups/wolf-fi/`, remove os pacotes e repositórios do Clover, instala o
Wolf-Fi, aplica o visual Pop e confere o resultado. Para voltar atrás:
`sudo wolf-fi-migrate-from-clover --rollback`.

## Começar

- [Documentação em português](docs/README.md)
- [Documentation in English](docs/en/README.md)
- [Como contribuir](docs/contribuindo.md)
- [Baixar as ISOs](https://github.com/wolf-fi-os-maintainers/wolf-fi/releases)
- Site: https://wolf-fi-os-maintainers.github.io/site/
- Repositório APT: https://wolf-fi-os-maintainers.github.io/wolf-fi/debian

**Versão atual:** `26.12.40` (Summit LTS, branch `main`) · **Alpha:** `27.01.11~alfa` (branch `alfa-27.01`, tag `27.01.9-alfa`).

## Equipe

- **floatingskies** — fundador e desenvolvedor principal
- **Gugamineyt13** — cofundador e testador
- **Casual Knowledge Group** — divulgação e comunidade no [Fluxer](https://fluxer.gg/EFkj5lJ9)

Veja [Equipe e créditos](docs/creditos.md).

Wolf-Fi OS — feito com café, paciência e software livre.

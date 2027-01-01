# Clover GNU/Linux

**Português** | [English](README.en.md)

Clover é uma distribuição Linux para o dia a dia, baseada no Devuan Excalibur e livre de `systemd` — pensada para ser a base de software de um futuro distante para hardware recondicionado que a **Green Caps** vai vender (se o estoque e o cronograma colaborarem). Ambas as edições oficiais usam KDE Plasma 6: Desktop com SysVinit e Summit com serviços OpenRC (SysVinit continua como PID 1).

Na prática, é o resultado de uma negociação entre dois extremos: o que **Float** (o nosso Ditador Benelovente para uma vida toda) queria em uma distro sem `systemd`,controle explícito, zero abstração opaca e pouca paciência para magia negra, e o freio de bom senso do **Gugamineyt13**, que garante que isso continue instalável, previsível e fácil o bastante para não exigir um manual de 1 milhão páginas antes do primeiro boot. O objetivo continua simples: reaproveitar hardware que ainda tem lenha para queimar, melhorar a base onde faz sentido e ter estrutura para aguentar o tranco sem fingir que é um laboratório da NASA.

## Edições

| Edição | Para quem |
|---|---|
| **Desktop** · `clover-amd64.iso` | Uso diário em máquinas reaproveitadas com KDE Plasma 6, Flat Remix Green e papel de parede Coast of Emerald |
| **Summit (LTS)** · `clover-summit-amd64.iso` | Trabalho, estudo e vida longa: Flat Remix Green, kernel LTS e atualizações calmas |

Todo ISO é offline: a instalação funciona sem internet

## O que a gente valoriza

- **Clareza:** toda ação mostra o comando antes de rodar e deixa log em `/var/log/clover/`, para quando quebrar você saber exatamente o que aconteceu (e quem culpar).
- **Controle sem atrito:** SysVinit no Desktop, OpenRC no Summit e `runit` opcional via Initmanager, flexibilidade de `init` sem transformar o uso diário em prova de certificação.
- **Continuidade:** `apt` e os repositórios do Devuan funcionam como você já conhece, somando ajustes e melhorias concretas sobre a base, para não quebrar essa porra.
- **Reusabilidade e estrutura:** feita para esticar a vida de hardware capenga
- **humor:** dá para ter resiliência de verdade e um toque humoristico, já que eu tou á 4 dias fazendo essa distro sem dormir direito

## Começando

- [Documentação em português](docs/README.md)
- [Documentation in English](docs/en/README.md)
- [Guia de contribuição](docs/contribuindo.md)
- [Manifesto Clover](docs/manifesto-clover.md)
- [Código de Conduta](CODE_OF_CONDUCT.md)
- [Baixar os ISOs](https://github.com/clover-devel/clover/releases)
- Site: https://clover-devel.github.io/site/
- Repositório APT: https://clover-devel.github.io/clover/debian

**Versão atual:** `26.12.40` (Summit LTS, branch `main`) · **Alfa:** `27.01.9~alfa` (branch `alfa-27.01`, tag `27.01.9-alfa`).

## Equipe

- **floatingskies (Float)**, BDFL, fundador e desenvolvedor principal
- **Gugamineyt13**, cofundador, testador e supervisão de usabilidade/estabilidade
- **Casual Knowledge Group**, divulgação e comunidade no [Fluxer](https://fluxer.gg/EFkj5lJ9)

Veja [Equipe e créditos](docs/creditos.md).

Clover GNU/Linux, feito para o software livre

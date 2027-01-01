# Documentação do Clover GNU/Linux / Clover GNU/Linux documentation

**Português** | [English](en/README.md)

Versão atual: **26.12.40** (Summit LTS, branch `main`, componente APT `main`). Linha alfa Desktop: **27.01.9~alfa** (tag `27.01.9-alfa`, branch `alfa-27.01`, componente APT `alfa`). Esquema `AA.MM.x`.

Current release line: **26.12.40** (Summit LTS, branch `main`, APT component `main`). Desktop alpha: **27.01.9~alfa** (tag `27.01.9-alfa`, branch `alfa-27.01`, APT component `alfa`). Version scheme: `YY.MM.x`.

O Clover é uma distro pequena, feita por um programador sem orçamento e por
um cara que também quer vender hardware recondicionado. Aqui estão os detalhes
de como ela funciona de verdade, sem promessa de departamento de marketing.

## Guias / Guides

| Assunto / Topic | Português | English |
|---|---|---|
| Propósito e filosofia / Purpose and philosophy | [proposito.md](proposito.md) | [en/proposito.md](en/proposito.md) |
| Recursos / Features | [features.md](features.md) | [en/features.md](en/features.md) |
| Perfis e edições / Profiles and editions | [clover-for-everyone.md](clover-for-everyone.md) | [en/clover-for-everyone.md](en/clover-for-everyone.md) |
| Summit LTS | [lts.md](lts.md) | [en/lts.md](en/lts.md) |
| Ferramentas de servidor | [servidor.md](servidor.md) | [en/servidor.md](en/servidor.md) |
| Versões / Versions | [versoes.md](versoes.md) | [en/versoes.md](en/versoes.md) |
| Plano 27.01 / 27.01 roadmap | [roadmap-27.01.md](roadmap-27.01.md) | [en/roadmap-27.01.md](en/roadmap-27.01.md) |
| Arquitetura e pacotes / Architecture and packages | [arquitetura.md](arquitetura.md) | [en/arquitetura.md](en/arquitetura.md) |
| Build da ISO e testes / ISO build and tests | [build.md](build.md) | [en/build.md](en/build.md) |
| Repositório APT / APT repository | [repositorio-apt.md](repositorio-apt.md) | [en/repositorio-apt.md](en/repositorio-apt.md) |
| CI/CD (GitHub Actions) | [ci-cd.md](ci-cd.md) | [en/ci-cd.md](en/ci-cd.md) |
| Solução de problemas / Troubleshooting | [solucao-de-problemas.md](solucao-de-problemas.md) | [en/solucao-de-problemas.md](en/solucao-de-problemas.md) |
| Equipe e créditos / Team and credits | [creditos.md](creditos.md) | [en/creditos.md](en/creditos.md) |
| Design do flagship: Clover Fluent / Flagship design: Clover Fluent | [design-clover-fluent.md](design-clover-fluent.md) | [en/design-clover-fluent.md](en/design-clover-fluent.md) |
| Como contribuir / Contributing | [contribuindo.md](contribuindo.md) | [en/contributing.md](en/contributing.md) |
| Manifesto Clover / Clover Manifesto | [manifesto-clover.md](manifesto-clover.md) | [en/manifesto-clover.md](en/manifesto-clover.md) |
| Código de Conduta / Code of Conduct | [../CODE_OF_CONDUCT.md](../CODE_OF_CONDUCT.md) | [en/code-of-conduct.md](en/code-of-conduct.md) |

Outros recursos / Other resources:

- [Historical refactor notes](archive/CHANGELOG_REFACTOR.md) · [Resumo da refatoração](archive/REFACTOR_SUMMARY.md)
- [Perfil da organização clover-devel / clover-devel organization profile](../org-profile/profile/README.md)
- [Guia rápido de contribuição / Quick contributing guide](../CONTRIBUTING.md)
- Site oficial / Official site: https://clover-devel.github.io/site/
- Repositório APT / APT repository: https://clover-devel.github.io/clover/debian

## Comandos rápidos / Quick commands

```bash
central-clover                 # Sucuri (Python + GTK 3)
clover-look flat-remix-green-light|flat-remix-green-dark|flat-remix-green-darkest|fluent|fluent-dark|light|dark|breeze|breeze-dark
clover-init status|list|set sysvinit|openrc|runit
clover-wallpaper-sync          # papel de parede do Plasma no SDDM
clover-migrate --check         # versão atual e estado do repositório
clover-doctor --text
scripts/check-release.sh       # confere a versao antes de lancar
clover-services
clover-rescue
clover-help
clover-conky list             # presets Conky e Clonky (wrapper: conky-manager2)
clover-snapshot --text        # resumo do Clover Snapshot
clover-snapshot --dry-run     # plano da ISO personalizada
clover-liquorix status        # estado do repositorio/kernel Liquorix
clover-power status           # perfis de energia (power-profiles-daemon)
clover-power set power-saver  # balanced | power-saver | performance
clover-thermal status         # temperatura, ventoinhas e Wi-Fi (MacBook/Broadcom)
sudo clover-thermal apply     # aplica o ajuste termico
clover-install
clover-update
yogurt search app              # Yogurt: APT + Flatpak + Homebrew + AM
yogurt install gh:owner/repo   # release GitHub/GitLab -> .deb -> APT
yogurt-gui                     # Yogurt GUI (GTK 3, Pamac/Shelly style)
```

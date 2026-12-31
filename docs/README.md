# Documentação do Wolf-Fi OS / Wolf-Fi OS documentation

**Português** | [English](en/README.md)

Versão atual: **26.12.40** (Summit LTS, branch `main`, componente APT `main`). Linha alfa Desktop/Lite: **27.01.11~alfa** (tag `27.01.9-alfa`, branch `alfa-27.01`, componente APT `alfa`). Esquema `AA.MM.x`.

Current release line: **26.12.40** (Summit LTS, branch `main`, APT component `main`). Desktop/Lite alpha: **27.01.11~alfa** (tag `27.01.9-alfa`, branch `alfa-27.01`, APT component `alfa`). Version scheme: `YY.MM.x`.

## Guias / Guides

| Assunto / Topic | Português | English |
|---|---|---|
| Propósito e filosofia / Purpose and philosophy | [proposito.md](proposito.md) | [en/proposito.md](en/proposito.md) |
| Recursos / Features | [features.md](features.md) | [en/features.md](en/features.md) |
| Perfis e edições / Profiles and editions | [wolf-fi-for-everyone.md](wolf-fi-for-everyone.md) | [en/wolf-fi-for-everyone.md](en/wolf-fi-for-everyone.md) |
| Summit LTS | [lts.md](lts.md) | [en/lts.md](en/lts.md) |
| Wolf-Fi Server | [servidor.md](servidor.md) | [en/servidor.md](en/servidor.md) |
| Versões / Versions | [versoes.md](versoes.md) | [en/versoes.md](en/versoes.md) |
| Plano 27.01 / 27.01 roadmap | [roadmap-27.01.md](roadmap-27.01.md) | [en/roadmap-27.01.md](en/roadmap-27.01.md) |
| Arquitetura e pacotes / Architecture and packages | [arquitetura.md](arquitetura.md) | [en/arquitetura.md](en/arquitetura.md) |
| Build da ISO e testes / ISO build and tests | [build.md](build.md) | [en/build.md](en/build.md) |
| Repositório APT / APT repository | [repositorio-apt.md](repositorio-apt.md) | [en/repositorio-apt.md](en/repositorio-apt.md) |
| CI/CD (GitHub Actions) | [ci-cd.md](ci-cd.md) | [en/ci-cd.md](en/ci-cd.md) |
| Solução de problemas / Troubleshooting | [solucao-de-problemas.md](solucao-de-problemas.md) | [en/solucao-de-problemas.md](en/solucao-de-problemas.md) |
| Equipe e créditos / Team and credits | [creditos.md](creditos.md) | [en/creditos.md](en/creditos.md) |
| Design do flagship: Wolf-Fi Fluent / Flagship design: Wolf-Fi Fluent | [design-wolf-fi-fluent.md](design-wolf-fi-fluent.md) | [en/design-wolf-fi-fluent.md](en/design-wolf-fi-fluent.md) |
| Como contribuir / Contributing | [contribuindo.md](contribuindo.md) | [en/contributing.md](en/contributing.md) |
| Migrar do Clover / Migrate from Clover | [migrar-do-clover.md](migrar-do-clover.md) | [en/migrar-do-clover.md](en/migrar-do-clover.md) |

Outros recursos / Other resources:

- [Perfil da organização wolf-fi-os-maintainers / wolf-fi-os-maintainers organization profile](../org-profile/profile/README.md)
- [Guia rápido de contribuição / Quick contributing guide](../CONTRIBUTING.md)
- Site oficial / Official site: https://wolf-fi-os-maintainers.github.io/site/
- Repositório APT / APT repository: https://wolf-fi-os-maintainers.github.io/wolf-fi/debian

## Comandos rápidos / Quick commands

```bash
central-wolf-fi                 # Sucuri (Python + GTK 3)
wolf-fi-look light|dark|fluent|fluent-dark|breeze|breeze-dark
wolf-fi-init status|list|set sysvinit|runit
wolf-fi-wallpaper-sync          # papel de parede do Plasma no SDDM
wolf-fi-migrate --check         # versão atual e estado do repositório
wolf-fi-doctor --text
scripts/check-release.sh       # confere a versao antes de lancar
wolf-fi-services
wolf-fi-rescue
wolf-fi-help
wolf-fi-conky list             # presets Conky e Clonky (wrapper: conky-manager2)
wolf-fi-snapshot --text        # resumo do Wolf-Fi Snapshot
wolf-fi-snapshot --dry-run     # plano da ISO personalizada
wolf-fi-liquorix status        # estado do repositorio/kernel Liquorix
wolf-fi-power status           # perfis de energia (power-profiles-daemon)
wolf-fi-power set power-saver  # balanced | power-saver | performance
wolf-fi-thermal status         # temperatura, ventoinhas e Wi-Fi (MacBook/Broadcom)
sudo wolf-fi-thermal apply     # aplica o ajuste termico
wolf-fi-install
wolf-fi-update
yogurt search app              # Yogurt: APT + Flatpak + Homebrew + AM
yogurt install gh:owner/repo   # release GitHub/GitLab -> .deb -> APT
yogurt-gui                     # Yogurt GUI (GTK 3, Pamac/Shelly style)
```

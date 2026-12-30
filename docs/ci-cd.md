# CI/CD (GitHub Actions)

**Português** | [English](en/ci-cd.md)

Cada edição tem o seu workflow de build, todos com o mesmo job de verificação (`verify-repo.sh --no-iso`):

| Workflow | Edição | ISO | Limite |
|---|---|---|---|
| `.github/workflows/build-iso.yml` | Desktop (KDE Plasma 6) | `wolf-fi-amd64.iso` | 2050 MB |
| `.github/workflows/build-iso-summit.yml` | Wolf-Fi Summit (LTS) | `wolf-fi-summit-amd64.iso` | 2050 MB |
| `.github/workflows/build-iso-server.yml` | Wolf-Fi Server | `wolf-fi-server-amd64.iso` | 1200 MB |
| `.github/workflows/build-iso-trinity.yml` | Wolf-Fi Lite Trinity | `wolf-fi-lite-trinity-amd64.iso` | 2050 MB |
| `.github/workflows/build-iso-summit-trinity.yml` | Wolf-Fi Summit Lite Trinity | `wolf-fi-summit-lite-trinity-amd64.iso` | 2050 MB |
| `.github/workflows/build-iso-openbox.yml` | Wolf-Fi Lite OpenBox | `wolf-fi-lite-openbox-amd64.iso` | 2050 MB |
| `.github/workflows/build-iso-summit-openbox.yml` | Wolf-Fi Summit Lite OpenBox | `wolf-fi-summit-lite-openbox-amd64.iso` | 2050 MB |

Todos os workflows de edição aceitam `workflow_dispatch` (`squash_comp`, `zstd_level`), rodam em `push` (tags `v*` e `main`) e em `pull_request` quando o workflow muda. Publicam a ISO, `SHA256SUMS`, `packages.manifest` e `backports.policy` como artefatos e em Releases `v*`. Os quatro workflows Lite seguem o mesmo modelo do de Summit: job `verify`, cache de debootstrap por edição, build via `scripts/build.sh`, `make check-size`, `verify-repo.sh --iso`, logs e artefatos com sufixo da edição (`-trinity`, `-summit-trinity`, `-openbox`, `-summit-openbox`).

## `.github/workflows/build-iso.yml`

Roda em `push` em `main` e em tags `v*`, em `pull_request` que mexe em config, packaging, scripts, Makefile ou no próprio workflow, e por `workflow_dispatch` (com os campos `squash_comp` e `zstd_level`).

Jobs:

1. **verify** (`ubuntu-24.04`): instala `shellcheck`, `python3-yaml` e `dpkg-dev`, e roda `scripts/verify-repo.sh --no-iso`.
2. **build-iso** (depende do verify):
   - instala `curl`, `wget`, `xz-utils`, `gpgv`, `xorriso`, `squashfs-tools`, `zstd`, `mtools`, `dosfstools`, `grub-pc-bin`, `grub-efi-amd64-bin`, `grub-common`, `dpkg-dev`, `python3-yaml` e `ovmf`;
   - guarda em cache (`actions/cache`) o `debootstrap`, a chave do Devuan e os `.deb` baixados (`$WOLF_FI_WORK/cache`), e tenta HTTPS se o HTTP do espelho falhar;
   - roda `scripts/build.sh` uma vez, com `WOLF_FI_MAX_ISO_MB=2050`, gerando `wolf-fi-amd64.iso` (SysVinit);
   - roda `make check-size MAX_ISO_MB=2050` (tamanho e `SHA256SUMS`);
   - roda `verify-repo.sh --iso dist/wolf-fi-amd64.iso`;
   - publica os artefatos `wolf-fi-amd64.iso`, `SHA256SUMS`, `packages.manifest` e `backports.policy`, além dos logs em `build-logs`;
   - em tags `v*`, cria uma GitHub Release com todos esses arquivos.
3. **smoke-iso** (depende do build-iso): instala `qemu-system-x86`, `ovmf` e `xorriso`, baixa a ISO e roda o boot em QEMU no modo BIOS (kernel/initrd extraídos) e no modo UEFI (`smoke-iso.sh --uefi`, boot real da ISO como CD-ROM pelo OVMF, com o GRUB). Os dois esperam `WOLF_FI_BOOT_OK init=init` na serial.

## `.github/workflows/build-repo.yml`

Roda em `push` em `main` que mexe em packaging, repo, upstream, config, `wolf-fi-logo.txt`, scripts do repositório ou no workflow, e por `workflow_dispatch`. Environment: `curl`, `apt-ftparchive`, `gnupg`. O site (`site/`) fica em repositório separado e não dispara este workflow.

Jobs:

1. **verify**: o mesmo lint, empacotamento e políticas (`verify-repo.sh --no-iso`).
2. **upstream**: instala as ferramentas de compilação e recompila cada pacote de `upstream/rebuild.conf` com `scripts/rebuild-upstream.sh`; artefato `upstream-debs`.
3. **publish**:
   - importa a chave do secret `WOLF_FI_GPG_PRIVATE_KEY` num chaveiro isolado em `$RUNNER_TEMP/wolf-fi-gnupg` (removido no fim do job) e pega o `KEYID`;
   - roda `scripts/build-repo.sh --out public --pool-extra upstream-pool --gpg-key "$KEYID"` (gera `packages.manifest`, `backports.policy`, `99-wolf-fi-repo` e `SHA256SUMS`);
   - roda `scripts/verify-repo.sh --no-iso --repo public`;
   - o `build-repo.sh` recusa `.deb` de editor (`code`/`codium`) e arquivos acima de 90 MB antes de publicar;
   - publica `public/` (somente o repositório APT, `apt.html` e um `index.html` curto) na branch `gh-pages` com `peaceiris/actions-gh-pages@v4`.

Concorrência: grupo `wolf-fi-apt-repo`, sem cancelar builds em andamento.

## Segredos

| Secret | Uso |
|---|---|
| `WOLF_FI_GPG_PRIVATE_KEY` | chave privada ASCII-armored que assina `InRelease` e `Release.gpg`. Obrigatória no job `publish`. |

Não há outros segredos. O `GITHUB_TOKEN` (com permissão `contents: write`) é usado para a branch `gh-pages` e para a Release.

### Trocar a chave

1. Gere uma chave RSA 4096 nova (`Wolf-Fi Archive Signing Key <wolf-fi-archive@users.noreply.github.com>`).
2. Exporte a pública para `repo/wolf-fi-archive-keyring.gpg` e para `packaging/wolf-fi-archive-keyring/usr/share/keyrings/wolf-fi-archive-keyring.gpg` (com `Version` novo no control do pacote).
3. Atualize o secret `WOLF_FI_GPG_PRIVATE_KEY`.
4. Faça push. O workflow recompila o repositório, assina com a chave nova e confere com a pública do git.

## GitHub Pages (APT e site em repositórios separados)

A organização `wolf-fi-os-maintainers` publica duas páginas independentes:

1. **Repositório APT (`wolf-fi-os-maintainers/wolf-fi`)**: a branch `gh-pages` publica `/wolf-fi/` (`https://wolf-fi-os-maintainers.github.io/wolf-fi/`). Continuam nela os arquivos do APT (`debian/`, `wolf-fi.list`, `wolf-fi-archive-keyring.gpg`, `InRelease`, `SHA256SUMS`, `packages.manifest`, `backports.policy`, `99-wolf-fi-repo`), a lista completa de pacotes em `apt.html` e um `index.html` curto que aponta para o site e para `apt.html`. O `build-repo.sh` não copia mais `site/` para o `gh-pages`.
2. **Site (`wolf-fi-os-maintainers/site`)**: repositório separado (`https://github.com/wolf-fi-os-maintainers/site`) com `index.html`, `assets/`, `build.py` e `.github/workflows/pages.yml`; publica em `https://wolf-fi-os-maintainers.github.io/site/`. O workflow busca `VERSION` no `wolf-fi-os-maintainers/wolf-fi`, conta as linhas de `https://wolf-fi-os-maintainers.github.io/wolf-fi/packages.manifest`, roda `build.py` (substitui `{{WOLF_FI_VERSION}}` e `{{REPO_PACKAGE_COUNT}}`) e publica o Pages. A fonte continua em `site/` no repositório principal e é exportada com `bash scripts/publish-site.sh --apply` (ou pelo script de migração).

## Migração do org antigo para `wolf-fi-os-maintainers`

O script de manutenção `scripts/migrate-to-wolf-fi-os-maintainers.sh` roda em dry-run por padrão; com `--apply` ele:

- reescreve referências antigas (`floatingskies/wolf-fi` e `wolf-fi-os-maintainers.github.io/wolf-fi`) nos arquivos rastreados;
- transfere `floatingskies/wolf-fi` para `wolf-fi-os-maintainers/wolf-fi` via `gh api` (ou só atualiza o `origin` se o repositório novo já existir);
- envia `main` e tags para o repositório novo;
- publica o site em `wolf-fi-os-maintainers/site` (`scripts/publish-site.sh`) e configura o Pages;
- publica o perfil da organização em `wolf-fi-os-maintainers/.github` (fonte em `org-profile/`);
- com `--apt`, roda `scripts/fix-old-repo-url.sh` para migrar `wolf-fi.list` e o pin `99-wolf-fi-repo` de instalações existentes.

O `fix-old-repo-url.sh` também está disponível separadamente para atualizar instalações antigas (`sudo bash scripts/fix-old-repo-url.sh`), e o `wolf-fi-migrate` faz a mesma troca de endereço antes do `apt-get update`.

## Rodando os workflows na mão

```bash
gh workflow run build-iso.yml  -f squash_comp=zstd -f zstd_level=19 --repo wolf-fi-os-maintainers/wolf-fi
gh workflow run build-iso-trinity.yml -f squash_comp=zstd -f zstd_level=19 --repo wolf-fi-os-maintainers/wolf-fi
gh workflow run build-iso-summit-trinity.yml -f squash_comp=zstd -f zstd_level=19 --repo wolf-fi-os-maintainers/wolf-fi
gh workflow run build-iso-openbox.yml -f squash_comp=zstd -f zstd_level=19 --repo wolf-fi-os-maintainers/wolf-fi
gh workflow run build-iso-summit-openbox.yml -f squash_comp=zstd -f zstd_level=19 --repo wolf-fi-os-maintainers/wolf-fi
gh workflow run build-repo.yml --repo wolf-fi-os-maintainers/wolf-fi
gh run list --repo wolf-fi-os-maintainers/wolf-fi
gh run watch <run-id> --repo wolf-fi-os-maintainers/wolf-fi
```

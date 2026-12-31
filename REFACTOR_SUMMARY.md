# Resumo da refatoração em 6 fases — Wolf-Fi OS

Data: dezembro de 2026 · Série 27.01 (`27.01.10~alfa`) · Branch `alfa-27.01`
Init: SysVinit padrão, runit opcional, sem systemd em execução.
Todas as ISOs são 100% offline (o netinstall existente não foi ampliado nem adicionado a novas edições).

## Arquitetura resultante

- `wolf-fi-core` (`/usr/lib/wolf-fi/wolf_fi_core/` e `/usr/lib/wolf-fi/libwolf_fi.sh`): biblioteca compartilhada, CLI unificada `wolf-fi`, detecção de edição/init, logs, erros, i18n gettext, sessão X11/Wayland, bridge de GUIs e validação de actions.d.
- `packaging/wolf-fi-core/usr/share/wolf-fi/schemas/actions-pack.schema.json`: contrato JSON formal dos packs da Sucuri.
- Camadas declarativas `config/layers/*`: `00-base-core`, `10-kernel-standard`, `10-kernel-lts`, `20-de-plasma6`, `20-de-trinity`, `20-de-openbox`, `20-headless-server`, `25-netinstall`. As listas antigas continuam sincronizadas por `scripts/compose-edition.sh`.
- Comandos legados (`wolf-fi-*`, `central-wolf-fi`, `yogurt`, etc.) preservados; a CLI `wolf-fi` roteia para eles.

## Fase 1 — Biblioteca/CLI unificada, gettext e `--fun`

- CLI `wolf-fi` com `--json`, `--dry-run`, `--text`, `--quiet` e `--fun`/`--no-fun`.
- `--fun` ativo por padrão no Desktop interativo; desativado em Summit, Server, JSON, texto, quiet e `--no-fun`.
- Gettext em `wolf_fi_core/i18n.py`, catálogos `pt_BR`/`en_US` (`.po`, `.pot`, `.mo`) e helpers `wolf_fi_t`/`wolf_fi_lang` no `libwolf_fi.sh`.

## Fase 2 — GUI/bridge, schema actions.d, elogind e Wayland opcional

- Bridge das GUIs para a CLI (`bridge.py`) e pack `wolf-fi actions schema`.
- Schema JSON aplicado a todos os packs `actions.d`; comando `wolf-fi actions validate`.
- `elogind` + `systemd-standalone-tmpfiles`/`systemd-standalone-sysusers` na camada base, sem systemd em execução.
- Wayland opcional e reversível: `wolf-fi-look x11|wayland` / `wolf-fi-look session x11|wayland` (X11 é o padrão).

## Fase 3 — Sandbox e hardening Summit/Server

- `wolf-fi-sandbox`: perfis Firejail para Firefox ESR, Chromium e Thunderbird em `/etc/firejail/wolf-fi-*.profile`, status de AppArmor, `run`, `enable`, `--json`, `--dry-run`.
- Ação opcional na Sucuri (`actions.d/60-wolf-fi-sandbox.json`) e perfil `sandbox` em `wolf-fi-profile`.
- `wolf-fi-hardening`: baseline sysctl, jail SSH do fail2ban e padrões UFW; aplicado automaticamente pelos pacotes release de Summit/Server/Summit Lite; auditado pelo `wolf-fi-doctor`.

## Fase 4 — Snapshots leves, bundle sanitizado e resgate offline

- `wolf-fi-presnapshot`: cópia leve de configuração crítica em `/var/lib/wolf-fi/presnapshots` (mantém 10), com `create`, `list`, `restore` e `prune`.
  - Ganchos automáticos: `DPkg::Pre-Invoke` em APT (`99wolf-fi-presnapshot`), `wolf-fi-liquorix install` e `wolf-fi-init set runit|sysvinit`.
- `wolf-fi-doctor --bundle [arquivo.tar.gz]`: gera pacote de suporte com relatório, serviços, hardware e logs, mascarando IPv4/IPv6/MAC, caminhos `/home`, e-mails, senhas/PSK/tokens e chaves privadas.
- `wolf-fi-rescue --scan` e `wolf-fi-rescue --repair [--target DEV] [--dry-run] [--json]`: detecta partições Linux/EFI e guia o reparo de GRUB, `/etc/fstab` e links `rc*.d` offline.

## Fase 5 — Look adaptativo, `wolf-fi-keys` e receitas no Yogurt

- `wolf-fi-look adaptive|auto|battery`: claro de dia (06h–18h), escuro à noite; com bateria < 20% em descarga, economia extrema desliga composição do KWin e para Picom. Opções `--dry-run`, `--json`, `--hour`.
- `wolf-fi-keys`: atalho Super+/ (W-slash no OpenBox), detecção de Plasma/Trinity/OpenBox, `--text`, `--json`, `--dry-run`, `apply`, `--popup`; keybind W-slash já incluso no `rc.xml` do OpenBox.
- Yogurt: receitas/combos (`yogurt recipes list|show|install NAME`) usando metapacotes APT (`wolf-fi-gaming`, `wolf-fi-devel`, `wolf-fi-multimedia`, `wolf-fi-design`, `wolf-fi-server`) e listas locais (`student`, `office`, `privacy`).

## Fase 6 — Lite unificada, builds reproduzíveis e validação

### Edições Lite unificadas

- `lite`: `config/editions/lite.env`, camadas `00-base-core 10-kernel-standard 20-de-trinity 20-de-openbox`.
- `summit-lite`: `config/editions/summit-lite.env`, camadas `00-base-core 10-kernel-lts 20-de-trinity 20-de-openbox`.
- As duas instalam Trinity e OpenBox offline; o login lista as duas sessões e o padrão pode ser escolhido com `WOLF_FI_DESKTOP_ENV=trinity|openbox` (padrão `trinity`). `/etc/wolf-fi/lite-environments` registra os dois ambientes.
- Novos pacotes de release: `wolf-fi-lite-release` e `wolf-fi-summit-lite-release` (identidades `lite` e `summit-lite`), conflitando com todos os releases antigos.
- Alvos antigos preservados como aliases no Makefile: `build-trinity`, `build-summit-trinity`, `build-openbox`, `build-summit-openbox` usam a ISO unificada com o nome legado e a sessão correspondente. As edições antigas e os workflows de release existentes continuam válidos.

### Builds reproduzíveis

- `SOURCE_DATE_EPOCH` derivado do commit atual (ou definido pelo usuário), exportado em `scripts/build.sh`, `scripts/03-build-iso.sh` e `scripts/make-local-pkgs.sh`; `LC_ALL=C`, `TZ=UTC`, `umask 022`.
- `scripts/make-local-pkgs.sh`: timestamps dos arquivos normalizados por `SOURCE_DATE_EPOCH`; `dpkg-deb --root-owner-group`.
- `scripts/03-build-iso.sh`: `mksquashfs` com `-reproducible`, `-mkfs-time`/`-all-time`, zstd com nível fixo e `-processors 1` por padrão; `grub-mkrescue`/xorriso com `--modification-date`; data do `backports.policy` derivada do epoch.
- Variável opcional `WOLF_FI_SQUASH_PROCESSORS` para paralelismo (padrão 1 para reprodutibilidade).

### Workflows

- `.github/workflows/lint.yml`: gatilho adicional no branch `alfa-27.01` e verificação das edições Lite unificadas e das opções de build reproduzível.
- Workflows de build/upload de release existentes e URLs de distribuição não foram alterados.

## Como construir cada ISO offline

Requisitos: Devuan/Debian com os pacotes de `scripts/01-debootstrap.sh` (debootstrap, squashfs-tools, zstd, xorriso, grub-pc-bin, grub-efi-amd64-bin, mtools, dosfstools, dpkg-dev) e acesso ao repositório/mirror configurado; Build como root via `scripts/build.sh`.

```bash
make verify                 # verify-repo.sh --no-iso
make debs                   # .deb locais em dist/pkgs
make build                  # Wolf-Fi Desktop       -> dist/wolf-fi-amd64.iso
make build-summit           # Wolf-Fi Summit (LTS)  -> dist/wolf-fi-summit-amd64.iso
make build-server           # Wolf-Fi Server        -> dist/wolf-fi-server-amd64.iso
make build-netinstall       # Netinstall (legado)  -> dist/wolf-fi-netinstall-amd64.iso
make build-lite             # Wolf-Fi Lite unificada (Trinity+OpenBox) -> dist/wolf-fi-lite-amd64.iso
make build-summit-lite      # Wolf-Fi Summit Lite (LTS, Trinity+OpenBox) -> dist/wolf-fi-summit-lite-amd64.iso
# Sessão padrão diferente no build: DESKTOP_ENV=openbox make build-lite
# Aliases legados (ISO unificada com nome antigo): build-trinity, build-summit-trinity, build-openbox, build-summit-openbox
# Qualquer edição: make build-edition EDITION=summit-lite
# Build reproduzível com epoch fixo:
SOURCE_DATE_EPOCH=1798761600 make build-lite
```

Saídas em `dist/`: ISO, `packages.manifest`, `backports.policy` e `SHA256SUMS`.

## Comandos novos e flags úteis

```text
wolf-fi --help | --json | --dry-run | --no-fun
wolf-fi actions validate|schema
wolf-fi session x11|wayland
wolf-fi-look x11|wayland
wolf-fi-look adaptive|auto|battery [--hour HH] [--dry-run] [--json]
wolf-fi-keys [status|list|apply] [--text|--json|--dry-run] | --popup
wolf-fi-sandbox [status|list|enable|run BROWSER] [--json] [--dry-run]
wolf-fi-hardening [status|apply] [--dry-run] [--json]
wolf-fi-presnapshot [create|list|restore ID|prune] [--reason T] [--dry-run] [--json]
wolf-fi-doctor --text | --bundle [ARQ.tar.gz]
wolf-fi-rescue --scan [--json] | --repair [--target DEV] [--dry-run] [--json]
yogurt recipes list|show NAME|install NAME [--dry-run] [--json]
wolf-fi-profile apply sandbox
```

## Validação executada

```bash
python3 -m unittest discover -s tests
bash scripts/verify-repo.sh --no-iso
bash scripts/check-release.sh
bash scripts/compose-edition.sh --check-all
bash -n scripts/*.sh packaging/wolf-fi-core/usr/lib/wolf-fi/libwolf_fi.sh
python3 -m py_compile packaging/wolf-fi-core/usr/lib/wolf-fi/wolf_fi_core/*.py
```

Cada fase foi validada antes da seguinte: testes unitários, `verify-repo.sh --no-iso`, `check-release.sh`, além de checagens diretas dos comandos novos (`--dry-run`/`--json`). A construção completa de ISOs e a validação visual em ambiente gráfico não foram executadas neste host; devem ser rodadas em uma máquina com os privilégios e dependências de build listados acima.

## Notas de compatibilidade e segurança

- Nenhuma ISO usa netinstall obrigatório; todas instalam pacotes offline a partir do repositório configurado no build.
- O repositório e as URLs oficiais (`wolf-fi-os-maintainers.github.io/wolf-fi/debian`) permanecem inalterados.
- Releases continuam mutuamente exclusivos (`Conflicts`/`Replaces`/`Provides: wolf-fi-release`).
- `wolf-fi-presnapshot` guarda apenas configuração crítica (poucos KiB) e limita o histórico a 10 snapshots.
- Bundles do `wolf-fi-doctor` são sanitizados e criados com permissão `0600`.

# Resumo da refatoração em 6 fases — Clover GNU/Linux

Data: dezembro de 2026 · Série 27.01 (`27.01.9~alfa`) · Branch `alfa-27.01`
Init: SysVinit padrão, runit opcional, sem systemd em execução.
Todas as ISOs são 100% offline (o netinstall existente não foi ampliado nem adicionado a novas edições).

## Arquitetura resultante

- `clover-core` (`/usr/lib/clover/clover_core/` e `/usr/lib/clover/libclover.sh`): biblioteca compartilhada, CLI unificada `clover`, detecção de edição/init, logs, erros, i18n gettext, sessão X11/Wayland, bridge de GUIs e validação de actions.d.
- `packaging/clover-core/usr/share/clover/schemas/actions-pack.schema.json`: contrato JSON formal dos packs da Sucuri.
- Camadas declarativas `config/layers/*`: `00-base-core`, `10-kernel-standard`, `10-kernel-lts`, `20-de-plasma6`, `20-de-trinity`, `20-de-openbox`, `20-headless-server`, `25-netinstall`. As listas antigas continuam sincronizadas por `scripts/compose-edition.sh`.
- Comandos legados (`clover-*`, `central-clover`, `yogurt`, etc.) preservados; a CLI `clover` roteia para eles.

## Fase 1 — Biblioteca/CLI unificada, gettext e `--fun`

- CLI `clover` com `--json`, `--dry-run`, `--text`, `--quiet` e `--fun`/`--no-fun`.
- `--fun` ativo por padrão no Desktop interativo; desativado em Summit, Server, JSON, texto, quiet e `--no-fun`.
- Gettext em `clover_core/i18n.py`, catálogos `pt_BR`/`en_US` (`.po`, `.pot`, `.mo`) e helpers `clover_t`/`clover_lang` no `libclover.sh`.

## Fase 2 — GUI/bridge, schema actions.d, elogind e Wayland opcional

- Bridge das GUIs para a CLI (`bridge.py`) e pack `clover actions schema`.
- Schema JSON aplicado a todos os packs `actions.d`; comando `clover actions validate`.
- `elogind` + `systemd-standalone-tmpfiles`/`systemd-standalone-sysusers` na camada base, sem systemd em execução.
- Wayland opcional e reversível: `clover-look x11|wayland` / `clover-look session x11|wayland` (X11 é o padrão).

## Fase 3 — Sandbox e hardening Summit/Server

- `clover-sandbox`: perfis Firejail para Firefox ESR, Chromium e Thunderbird em `/etc/firejail/clover-*.profile`, status de AppArmor, `run`, `enable`, `--json`, `--dry-run`.
- Ação opcional na Sucuri (`actions.d/60-clover-sandbox.json`) e perfil `sandbox` em `clover-profile`.
- `clover-hardening`: baseline sysctl, jail SSH do fail2ban e padrões UFW; aplicado automaticamente pelos pacotes release de Summit/Server/Summit Lite; auditado pelo `clover-doctor`.

## Fase 4 — Snapshots leves, bundle sanitizado e resgate offline

- `clover-presnapshot`: cópia leve de configuração crítica em `/var/lib/clover/presnapshots` (mantém 10), com `create`, `list`, `restore` e `prune`.
  - Ganchos automáticos: `DPkg::Pre-Invoke` em APT (`99clover-presnapshot`), `clover-liquorix install` e `clover-init set runit|sysvinit`.
- `clover-doctor --bundle [arquivo.tar.gz]`: gera pacote de suporte com relatório, serviços, hardware e logs, mascarando IPv4/IPv6/MAC, caminhos `/home`, e-mails, senhas/PSK/tokens e chaves privadas.
- `clover-rescue --scan` e `clover-rescue --repair [--target DEV] [--dry-run] [--json]`: detecta partições Linux/EFI e guia o reparo de GRUB, `/etc/fstab` e links `rc*.d` offline.

## Fase 5 — Look adaptativo, `clover-keys` e receitas no Yogurt

- `clover-look adaptive|auto|battery`: claro de dia (06h–18h), escuro à noite; com bateria < 20% em descarga, economia extrema desliga composição do KWin e para Picom. Opções `--dry-run`, `--json`, `--hour`.
- `clover-keys`: atalho Super+/ (W-slash no OpenBox), detecção de Plasma/Trinity/OpenBox, `--text`, `--json`, `--dry-run`, `apply`, `--popup`; keybind W-slash já incluso no `rc.xml` do OpenBox.
- Yogurt: receitas/combos (`yogurt recipes list|show|install NAME`) usando metapacotes APT (`clover-gaming`, `clover-devel`, `clover-multimedia`, `clover-design`, `clover-server`) e listas locais (`student`, `office`, `privacy`).

## Fase 6 — Lite unificada, builds reproduzíveis e validação

### Edições Lite unificadas

- `lite`: `config/editions/lite.env`, camadas `00-base-core 10-kernel-standard 20-de-trinity 20-de-openbox`.
- `summit-lite`: `config/editions/summit-lite.env`, camadas `00-base-core 10-kernel-lts 20-de-trinity 20-de-openbox`.
- As duas instalam Trinity e OpenBox offline; o login lista as duas sessões e o padrão pode ser escolhido com `CLOVER_DESKTOP_ENV=trinity|openbox` (padrão `trinity`). `/etc/clover/lite-environments` registra os dois ambientes.
- Novos pacotes de release: `clover-lite-release` e `clover-summit-lite-release` (identidades `lite` e `summit-lite`), conflitando com todos os releases antigos.
- Alvos antigos preservados como aliases no Makefile: `build-trinity`, `build-summit-trinity`, `build-openbox`, `build-summit-openbox` usam a ISO unificada com o nome legado e a sessão correspondente. As edições antigas e os workflows de release existentes continuam válidos.

### Builds reproduzíveis

- `SOURCE_DATE_EPOCH` derivado do commit atual (ou definido pelo usuário), exportado em `scripts/build.sh`, `scripts/03-build-iso.sh` e `scripts/make-local-pkgs.sh`; `LC_ALL=C`, `TZ=UTC`, `umask 022`.
- `scripts/make-local-pkgs.sh`: timestamps dos arquivos normalizados por `SOURCE_DATE_EPOCH`; `dpkg-deb --root-owner-group`.
- `scripts/03-build-iso.sh`: `mksquashfs` com `-reproducible`, `-mkfs-time`/`-all-time`, zstd com nível fixo e `-processors 1` por padrão; `grub-mkrescue`/xorriso com `--modification-date`; data do `backports.policy` derivada do epoch.
- Variável opcional `CLOVER_SQUASH_PROCESSORS` para paralelismo (padrão 1 para reprodutibilidade).

### Workflows

- `.github/workflows/lint.yml`: gatilho adicional no branch `alfa-27.01` e verificação das edições Lite unificadas e das opções de build reproduzível.
- Workflows de build/upload de release existentes e URLs de distribuição não foram alterados.

## Como construir cada ISO offline

Requisitos: Devuan/Debian com os pacotes de `scripts/01-debootstrap.sh` (debootstrap, squashfs-tools, zstd, xorriso, grub-pc-bin, grub-efi-amd64-bin, mtools, dosfstools, dpkg-dev) e acesso ao repositório/mirror configurado; Build como root via `scripts/build.sh`.

```bash
make verify                 # verify-repo.sh --no-iso
make debs                   # .deb locais em dist/pkgs
make build                  # Clover Desktop       -> dist/clover-amd64.iso
make build-summit           # Clover Summit (LTS)  -> dist/clover-summit-amd64.iso
make build-server           # Clover Server        -> dist/clover-server-amd64.iso
make build-netinstall       # Netinstall (legado)  -> dist/clover-netinstall-amd64.iso
make build-lite             # Clover Lite unificada (Trinity+OpenBox) -> dist/clover-lite-amd64.iso
make build-summit-lite      # Clover Summit Lite (LTS, Trinity+OpenBox) -> dist/clover-summit-lite-amd64.iso
# Sessão padrão diferente no build: DESKTOP_ENV=openbox make build-lite
# Aliases legados (ISO unificada com nome antigo): build-trinity, build-summit-trinity, build-openbox, build-summit-openbox
# Qualquer edição: make build-edition EDITION=summit-lite
# Build reproduzível com epoch fixo:
SOURCE_DATE_EPOCH=1798761600 make build-lite
```

Saídas em `dist/`: ISO, `packages.manifest`, `backports.policy` e `SHA256SUMS`.

## Comandos novos e flags úteis

```text
clover --help | --json | --dry-run | --no-fun
clover actions validate|schema
clover session x11|wayland
clover-look x11|wayland
clover-look adaptive|auto|battery [--hour HH] [--dry-run] [--json]
clover-keys [status|list|apply] [--text|--json|--dry-run] | --popup
clover-sandbox [status|list|enable|run BROWSER] [--json] [--dry-run]
clover-hardening [status|apply] [--dry-run] [--json]
clover-presnapshot [create|list|restore ID|prune] [--reason T] [--dry-run] [--json]
clover-doctor --text | --bundle [ARQ.tar.gz]
clover-rescue --scan [--json] | --repair [--target DEV] [--dry-run] [--json]
yogurt recipes list|show NAME|install NAME [--dry-run] [--json]
clover-profile apply sandbox
```

## Validação executada

```bash
python3 -m unittest discover -s tests
bash scripts/verify-repo.sh --no-iso
bash scripts/check-release.sh
bash scripts/compose-edition.sh --check-all
bash -n scripts/*.sh packaging/clover-core/usr/lib/clover/libclover.sh
python3 -m py_compile packaging/clover-core/usr/lib/clover/clover_core/*.py
```

Cada fase foi validada antes da seguinte: testes unitários, `verify-repo.sh --no-iso`, `check-release.sh`, além de checagens diretas dos comandos novos (`--dry-run`/`--json`). A construção completa de ISOs e a validação visual em ambiente gráfico não foram executadas neste host; devem ser rodadas em uma máquina com os privilégios e dependências de build listados acima.

## Notas de compatibilidade e segurança

- Nenhuma ISO usa netinstall obrigatório; todas instalam pacotes offline a partir do repositório configurado no build.
- O repositório e as URLs oficiais (`clover-devel.github.io/clover/debian`) permanecem inalterados.
- Releases continuam mutuamente exclusivos (`Conflicts`/`Replaces`/`Provides: clover-release`).
- `clover-presnapshot` guarda apenas configuração crítica (poucos KiB) e limita o histórico a 10 snapshots.
- Bundles do `clover-doctor` são sanitizados e criados com permissão `0600`.

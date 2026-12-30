# Clover (clover) - Makefile
# Atalhos para validar, construir, testar, limpar e verificar as ISOs.
#
# Edições (build-iso separados, todos baseados no Devuan estável):
#   make build         Clover GNU/Linux (Desktop)   -> clover-amd64.iso
#   make build-summit  Clover Summit          -> clover-summit-amd64.iso
#   make build-server  Clover Server       -> clover-server-amd64.iso
#   make build-lite    Clover Lite unificada (Trinity + OpenBox offline) -> clover-lite-amd64.iso
#   make build-summit-lite Clover Summit Lite (LTS, Trinity + OpenBox) -> clover-summit-lite-amd64.iso
#   make build-all     constrói as ISOs principais em sequência (alvos Trinity/OpenBox antigos seguem como aliases)

SHELL       := /bin/bash
WORK_DIR    ?= /tmp/clover-build
DIST_DIR    ?= dist
MAX_ISO_MB  ?= 2050
ISO_NAME    ?= clover-amd64.iso
ISO_FILE    := $(DIST_DIR)/$(ISO_NAME)

.PHONY: all build build-summit build-server build-netinstall build-lite build-summit-lite build-trinity build-summit-trinity build-openbox build-summit-openbox build-all build-edition _build-edition \
        clean check-size verify shellcheck smoke-iso repo upstream-rebuild help \
        layers-check lint debs actions-validate

# Declarative layers (config/layers/) compose every edition package list.
# Corrections in 00-base-core or 10-kernel-* reach all ISOs automatically.
LAYERS_DIR   := config/layers
COMPOSE      := bash scripts/compose-edition.sh
EDITIONS     := desktop summit server netinstall trinity summit-trinity openbox summit-openbox lite summit-lite

all: build

## build: valida o repositório, constrói a ISO Desktop (root) e confere o tamanho
build: verify
	@$(MAKE) --no-print-directory _build-edition CLOVER_EDITION=desktop \
		ISO_NAME=clover-amd64.iso MAX_ISO_MB=2050

## build-summit: valida o repositório, constrói a ISO Clover Summit e confere o tamanho
build-summit: verify
	@$(MAKE) --no-print-directory _build-edition CLOVER_EDITION=summit \
		ISO_NAME=clover-summit-amd64.iso MAX_ISO_MB=2050

## build-server: valida o repositório, constrói a ISO Clover Server e confere o tamanho
build-server: verify
	@$(MAKE) --no-print-directory _build-edition CLOVER_EDITION=server \
		ISO_NAME=clover-server-amd64.iso MAX_ISO_MB=1200

## build-netinstall: valida o repositório, constrói a ISO Clover Netinstall e confere o tamanho
build-netinstall: verify
	@$(MAKE) --no-print-directory _build-edition CLOVER_EDITION=netinstall \
		ISO_NAME=clover-netinstall-amd64.iso MAX_ISO_MB=1200

## build-lite: valida o repositório, constrói a ISO Clover Lite (Trinity + OpenBox offline)
build-lite: verify
	@$(MAKE) --no-print-directory _build-edition CLOVER_EDITION=lite \
		ISO_NAME=clover-lite-amd64.iso MAX_ISO_MB=2050 DESKTOP_ENV=$(if $(DESKTOP_ENV),$(DESKTOP_ENV),trinity)

## build-summit-lite: valida o repositório, constrói a ISO Clover Summit Lite (LTS, Trinity + OpenBox offline)
build-summit-lite: verify
	@$(MAKE) --no-print-directory _build-edition CLOVER_EDITION=summit-lite \
		ISO_NAME=clover-summit-lite-amd64.iso MAX_ISO_MB=2050 DESKTOP_ENV=$(if $(DESKTOP_ENV),$(DESKTOP_ENV),trinity)

## build-trinity: alias legado de build-lite (ISO clover-lite-trinity-amd64.iso, sessão Trinity)
build-trinity: verify
	@$(MAKE) --no-print-directory _build-edition CLOVER_EDITION=lite \
		ISO_NAME=clover-lite-trinity-amd64.iso MAX_ISO_MB=2050 DESKTOP_ENV=trinity

## build-summit-trinity: alias legado de build-summit-lite (ISO clover-summit-lite-trinity-amd64.iso, sessão Trinity)
build-summit-trinity: verify
	@$(MAKE) --no-print-directory _build-edition CLOVER_EDITION=summit-lite \
		ISO_NAME=clover-summit-lite-trinity-amd64.iso MAX_ISO_MB=2050 DESKTOP_ENV=trinity

## build-openbox: alias legado de build-lite (ISO clover-lite-openbox-amd64.iso, sessão OpenBox)
build-openbox: verify
	@$(MAKE) --no-print-directory _build-edition CLOVER_EDITION=lite \
		ISO_NAME=clover-lite-openbox-amd64.iso MAX_ISO_MB=2050 DESKTOP_ENV=openbox

## build-summit-openbox: alias legado de build-summit-lite (ISO clover-summit-lite-openbox-amd64.iso, sessão OpenBox)
build-summit-openbox: verify
	@$(MAKE) --no-print-directory _build-edition CLOVER_EDITION=summit-lite \
		ISO_NAME=clover-summit-lite-openbox-amd64.iso MAX_ISO_MB=2050 DESKTOP_ENV=openbox

## build-all: constrói as ISOs Desktop, Summit, Summit Lite, Server, Netinstall e Lite unificada
build-all: build-summit build-summit-lite build-server build-netinstall build-lite build
	@echo "[clover] Todas as ISOs foram construídas em $(DIST_DIR)."

## build-edition: constrói qualquer edição a partir das camadas (ex.: make build-edition EDITION=summit)
build-edition: verify
	@if [ -z "$(EDITION)" ]; then echo "uso: make build-edition EDITION=<$(EDITIONS)>" >&2; exit 2; fi
	@$(COMPOSE) $(EDITION) >/dev/null
	@ISO="$$(bash -c 'export CLOVER_EDITION="$(EDITION)"; . scripts/edition.sh; clover_load_edition "$$PWD" >/dev/null && printf "%s %s" "$$CLOVER_ISO_NAME" "$$CLOVER_MAX_ISO_MB"')"; \
		set -- $$ISO; \
		$(MAKE) --no-print-directory _build-edition CLOVER_EDITION=$(EDITION) ISO_NAME="$$1" MAX_ISO_MB="$$2"

_build-edition:
	sudo env CLOVER_EDITION=$(CLOVER_EDITION) CLOVER_ISO_NAME=$(ISO_NAME) \
		$(if $(DESKTOP_ENV),CLOVER_DESKTOP_ENV=$(DESKTOP_ENV)) \
		CLOVER_WORK=$(WORK_DIR) CLOVER_DIST=$(abspath $(DIST_DIR)) \
		CLOVER_MAX_ISO_MB=$(MAX_ISO_MB) bash scripts/build.sh
	@$(MAKE) --no-print-directory check-size ISO_NAME=$(ISO_NAME) MAX_ISO_MB=$(MAX_ISO_MB)

## verify: roda lint, checagem de pacotes .deb, políticas e smoke da ISO (se existir)
verify:
	bash scripts/verify-repo.sh

## layers-check: confere se config/packages*.list batem com config/layers/
layers-check:
	$(COMPOSE) --check-all

## debs: constrói os pacotes .deb locais em dist/pkgs (dpkg-deb)
debs:
	bash scripts/make-local-pkgs.sh $(CURDIR)/dist/pkgs

## actions-validate: valida o esquema JSON dos action packs (actions.d)
actions-validate:
	python3 packaging/clover-core/usr/local/bin/clover actions validate

## lint: shellcheck, Python (ruff/flake8), actions JSON e testes unitários
lint: actions-validate
	bash -n scripts/*.sh packaging/clover-core/usr/lib/clover/libclover.sh
	python3 -m pytest -q tests || python3 -m unittest discover -s tests -v
	@if command -v shellcheck >/dev/null 2>&1; then \
		find scripts packaging -type f \( -path '*/usr/local/bin/*' -o -name '*.sh' -o -path '*/etc/init.d/*' \) ! -name 'verify-repo.sh' -print | \
		while IFS= read -r f; do head -1 "$$f" | grep -q python || echo "$$f"; done | \
		xargs -r shellcheck -S error --shell=bash; \
	else echo "[clover] shellcheck not installed; skipped"; fi

## check-release: confere versões e consistência antes de lançar (somente leitura)
check-release:
	bash scripts/check-release.sh

## shellcheck: alias de verify (lint estático)
shellcheck: verify

## check-size: verifica limite de $(MAX_ISO_MB) MB e o SHA256SUMS
check-size:
	@if [ ! -f "$(ISO_FILE)" ]; then \
		echo "[clover] Nenhuma ISO encontrada em $(ISO_FILE)"; exit 1; \
	fi; \
	SIZE=$$(stat -c %s "$(ISO_FILE)"); \
	MAXBYTES=$$(( $(MAX_ISO_MB) * 1000000 )); \
	GB=$$(awk "BEGIN{printf \"%.2f\", $$SIZE/1000000000}"); \
	printf "[clover] ISO: %s\n[clover] Tamanho: %s bytes (%s GB)\n" "$(ISO_FILE)" "$$SIZE" "$$GB"; \
	if [ "$$SIZE" -gt "$$MAXBYTES" ]; then \
		echo "[clover] FALHA: a ISO passou do limite de $(MAX_ISO_MB) MB!"; exit 1; \
	fi; \
	echo "[clover] OK: dentro do limite de $(MAX_ISO_MB) MB."; \
	if [ -f "$(DIST_DIR)/SHA256SUMS" ]; then \
		( cd "$(DIST_DIR)" && sha256sum -c SHA256SUMS ); \
	else \
		echo "[clover] AVISO: $(DIST_DIR)/SHA256SUMS não encontrado."; \
	fi

## smoke-iso: boota a ISO em QEMU e espera o marcador de boot (CLOVER_BOOT_OK)
smoke-iso:
	bash scripts/smoke-iso.sh "$(ISO_FILE)"

## repo: gera o repositório APT (mini-PPA) local em repo-out/ (opcional: GPG_KEY=...)
repo: verify
	bash scripts/build-repo.sh --out repo-out $(if $(GPG_KEY),--gpg-key $(GPG_KEY),)

## upstream-rebuild: recompila um pacote upstream com patches (ex.: make upstream-rebuild PKG=nano)
upstream-rebuild:
	@if [ -z "$(PKG)" ]; then echo "uso: make upstream-rebuild PKG=<pacote>"; exit 1; fi
	sudo bash scripts/rebuild-upstream.sh "$(PKG)" "$(CURDIR)/upstream-pool"

## clean: desmonta o chroot e remove temporários, ISO e artefatos
clean:
	@if [ "$$(id -u)" -eq 0 ]; then \
		for w in /tmp/clover-build /tmp/clover-build-summit /tmp/clover-build-server; do \
			for d in $$w/chroot/dev/pts $$w/chroot/dev $$w/chroot/proc $$w/chroot/sys $$w/chroot/run; do \
				mountpoint -q "$$d" && umount "$$d" || true; \
			done; \
			rm -rf $$w; \
		done; \
	else \
		sudo bash -c 'for w in /tmp/clover-build /tmp/clover-build-summit /tmp/clover-build-server; do for d in $$w/chroot/dev/pts $$w/chroot/dev $$w/chroot/proc $$w/chroot/sys $$w/chroot/run; do mountpoint -q "$$d" && umount "$$d" || true; done; rm -rf $$w; done'; \
	fi
	rm -rf $(DIST_DIR)/*.iso $(DIST_DIR)/SHA256SUMS $(DIST_DIR)/*.manifest $(DIST_DIR)/*.policy
	rm -rf repo-out public upstream-pool
	@echo "[clover] Limpeza concluída."

## help: mostra os alvos disponíveis
help:
	@echo "Clover (clover) - alvos disponíveis:"
	@grep -E '^## ' $(MAKEFILE_LIST) | sed 's/^## /  make /'

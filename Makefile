# Wolf-Fi OS - Makefile
# Atalhos para validar, construir, testar, limpar e verificar as ISOs.
#
# Edições (build-iso separados, todos baseados no Devuan estável + SysVinit):
#   make build         Wolf-Fi OS Desktop (KDE Plasma 6) -> wolf-fi-amd64.iso
#   make build-summit  Wolf-Fi Summit LTS (KDE Plasma 6) -> wolf-fi-summit-amd64.iso
#   make build-server  Wolf-Fi Server (headless)         -> wolf-fi-server-amd64.iso
#   make build-netinstall Wolf-Fi Netinstall (KDE Plasma 6) -> wolf-fi-netinstall-amd64.iso
#   make build-all     constrói todas as ISOs em sequência
#
# Apenas KDE Plasma 6 e Server: Trinity, OpenBox e Lite foram removidos.

SHELL       := /bin/bash
WORK_DIR    ?= /tmp/wolf-fi-build
DIST_DIR    ?= dist
MAX_ISO_MB  ?= 2050
ISO_NAME    ?= wolf-fi-amd64.iso
ISO_FILE    := $(DIST_DIR)/$(ISO_NAME)

.PHONY: all build build-summit build-server build-netinstall build-all build-edition _build-edition \
        clean check-size verify shellcheck smoke-iso repo upstream-rebuild help \
        layers-check lint debs actions-validate check-release

EDITIONS := desktop summit server netinstall

all: build

## build: valida o repositório, constrói a ISO Desktop (KDE Plasma 6) e confere o tamanho
build: verify
	@$(MAKE) --no-print-directory _build-edition WOLF_FI_EDITION=desktop \
		ISO_NAME=wolf-fi-amd64.iso MAX_ISO_MB=2050

## build-summit: valida o repositório, constrói a ISO Wolf-Fi Summit LTS (KDE Plasma 6)
build-summit: verify
	@$(MAKE) --no-print-directory _build-edition WOLF_FI_EDITION=summit \
		ISO_NAME=wolf-fi-summit-amd64.iso MAX_ISO_MB=2050

## build-server: valida o repositório, constrói a ISO Wolf-Fi Server (headless)
build-server: verify
	@$(MAKE) --no-print-directory _build-edition WOLF_FI_EDITION=server \
		ISO_NAME=wolf-fi-server-amd64.iso MAX_ISO_MB=1200

## build-netinstall: valida o repositório, constrói a ISO Wolf-Fi Netinstall (KDE Plasma 6)
build-netinstall: verify
	@$(MAKE) --no-print-directory _build-edition WOLF_FI_EDITION=netinstall \
		ISO_NAME=wolf-fi-netinstall-amd64.iso MAX_ISO_MB=1300

## build-all: constrói as ISOs Desktop, Summit LTS, Server e Netinstall
build-all: build-summit build-server build-netinstall build
	@echo "[wolf-fi] Todas as ISOs foram construídas em $(DIST_DIR)."

## build-edition: constrói qualquer edição a partir das camadas (ex.: make build-edition EDITION=summit)
build-edition: verify
	@if [ -z "$(EDITION)" ]; then echo "uso: make build-edition EDITION=<$(EDITIONS)>" >&2; exit 2; fi
	@bash scripts/compose-edition.sh $(EDITION) >/dev/null
	@ISO="$$(bash -c 'export WOLF_FI_EDITION="$(EDITION)"; . scripts/edition.sh; wolf_fi_load_edition "$$PWD" >/dev/null && printf "%s %s" "$$WOLF_FI_ISO_NAME" "$$WOLF_FI_MAX_ISO_MB"')"; \
		set -- $$ISO; \
		$(MAKE) --no-print-directory _build-edition WOLF_FI_EDITION=$(EDITION) ISO_NAME="$$1" MAX_ISO_MB="$$2"

_build-edition:
	sudo env WOLF_FI_EDITION=$(WOLF_FI_EDITION) WOLF_FI_ISO_NAME=$(ISO_NAME) \
		WOLF_FI_WORK=$(WORK_DIR) WOLF_FI_DIST=$(abspath $(DIST_DIR)) \
		WOLF_FI_MAX_ISO_MB=$(MAX_ISO_MB) bash scripts/build.sh
	@$(MAKE) --no-print-directory check-size ISO_NAME=$(ISO_NAME) MAX_ISO_MB=$(MAX_ISO_MB)

## verify: roda lint, checagem de pacotes .deb, políticas e smoke da ISO (se existir)
verify:
	bash scripts/verify-repo.sh

## layers-check: confere se config/packages*.list batem com config/layers/
layers-check:
	bash scripts/compose-edition.sh --check-all

## debs: constrói os pacotes .deb locais em dist/pkgs (dpkg-deb)
debs:
	bash scripts/make-local-pkgs.sh $(CURDIR)/dist/pkgs

## actions-validate: valida o esquema JSON dos action packs (actions.d)
actions-validate:
	python3 packaging/wolf-fi-core/usr/local/bin/wolf-fi actions validate

## lint: shellcheck, Python (ruff/flake8), actions JSON e testes unitários
lint: actions-validate
	bash -n scripts/*.sh packaging/wolf-fi-core/usr/lib/wolf-fi/libwolf_fi.sh
	python3 -m pytest -q tests || python3 -m unittest discover -s tests -v
	@if command -v shellcheck >/dev/null 2>&1; then \
		find scripts packaging -type f \( -path '*/usr/local/bin/*' -o -name '*.sh' -o -path '*/etc/init.d/*' \) ! -name 'verify-repo.sh' -print | \
		while IFS= read -r f; do head -1 "$$f" | grep -q python || echo "$$f"; done | \
		xargs -r shellcheck -S error --shell=bash; \
	else echo "[wolf-fi] shellcheck not installed; skipped"; fi

## check-release: confere versões e consistência antes de lançar (somente leitura)
check-release:
	bash scripts/check-release.sh

## shellcheck: alias de verify (lint estático)
shellcheck: verify

## check-size: verifica limite de $(MAX_ISO_MB) MB e o SHA256SUMS
check-size:
	@if [ ! -f "$(ISO_FILE)" ]; then \
		echo "[wolf-fi] Nenhuma ISO encontrada em $(ISO_FILE)"; exit 1; \
	fi; \
	SIZE=$$(stat -c %s "$(ISO_FILE)"); \
	MAXBYTES=$$(( $(MAX_ISO_MB) * 1000000 )); \
	GB=$$(awk "BEGIN{printf \"%.2f\", $$SIZE/1000000000}"); \
	printf "[wolf-fi] ISO: %s\n[wolf-fi] Tamanho: %s bytes (%s GB)\n" "$(ISO_FILE)" "$$SIZE" "$$GB"; \
	if [ "$$SIZE" -gt "$$MAXBYTES" ]; then \
		echo "[wolf-fi] FALHA: a ISO passou do limite de $(MAX_ISO_MB) MB!"; exit 1; \
	fi; \
	echo "[wolf-fi] OK: dentro do limite de $(MAX_ISO_MB) MB."; \
	if [ -f "$(DIST_DIR)/SHA256SUMS" ]; then \
		( cd "$(DIST_DIR)" && sha256sum -c SHA256SUMS ); \
	else \
		echo "[wolf-fi] AVISO: $(DIST_DIR)/SHA256SUMS não encontrado."; \
	fi

## smoke-iso: boota a ISO em QEMU e espera o marcador de boot (WOLF_FI_BOOT_OK)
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
		for w in /tmp/wolf-fi-build /tmp/wolf-fi-build-summit /tmp/wolf-fi-build-server; do \
			for d in $$w/chroot/dev/pts $$w/chroot/dev $$w/chroot/proc $$w/chroot/sys $$w/chroot/run; do \
				mountpoint -q "$$d" && umount "$$d" || true; \
			done; \
			rm -rf $$w; \
		done; \
	else \
		sudo bash -c 'for w in /tmp/wolf-fi-build /tmp/wolf-fi-build-summit /tmp/wolf-fi-build-server; do for d in $$w/chroot/dev/pts $$w/chroot/dev $$w/chroot/proc $$w/chroot/sys $$w/chroot/run; do mountpoint -q "$$d" && umount "$$d" || true; done; rm -rf $$w; done'; \
	fi
	rm -rf $(DIST_DIR)/*.iso $(DIST_DIR)/SHA256SUMS $(DIST_DIR)/*.manifest $(DIST_DIR)/*.policy
	rm -rf repo-out public upstream-pool
	@echo "[wolf-fi] Limpeza concluída."

## help: mostra os alvos disponíveis
help:
	@echo "Wolf-Fi OS - alvos disponíveis:"
	@grep -E '^## ' $(MAKEFILE_LIST) | sed 's/^## /  make /'

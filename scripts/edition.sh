#!/usr/bin/env bash
# Wolf-Fi OS - edition.sh
# ---------------------------------------------------------------------------
# Loads config/editions/<edition>.env (desktop, summit, server) and exports
# the edition variables used by the build scripts:
#   WOLF_FI_EDITION        desktop | summit | server | netinstall
#   WOLF_FI_EDITION_NAME   display name (Wolf-Fi OS, Wolf-Fi Summit, Servermaster, Wolf-Fi Netinstall)
#   WOLF_FI_EDITION_KIND   Desktop | LTS | Server | Netinstall
#   WOLF_FI_DESKTOP_ENV    kde | none
#   WOLF_FI_ISO_NAME       ISO file name
#   WOLF_FI_PACKAGES_LIST  absolute path to the package list
#   WOLF_FI_KERNEL         backports | lts
#   WOLF_FI_DESKTOP        1 or 0
#   WOLF_FI_SERVER         1 or 0
#   WOLF_FI_LTS            1 or 0
#   WOLF_FI_MAX_ISO_MB     maximum ISO size
# The environment already set by the caller wins over the defaults.
# ---------------------------------------------------------------------------

wolf_fi_load_edition() {
    local root="$1"
    local ed="${WOLF_FI_EDITION:-desktop}"
    local env_file
    case "$ed" in
        desktop|summit|server|netinstall) ;;
        *) echo "ERRO: edição desconhecida: $ed (use desktop, summit, server ou netinstall; apenas KDE Plasma 6 e Server)." >&2; return 1 ;;
    esac
    env_file="$root/config/editions/$ed.env"
    if [ ! -f "$env_file" ]; then
        echo "ERRO: arquivo de edição ausente: $env_file" >&2
        return 1
    fi
    # shellcheck disable=SC1090
    set -a
    . "$env_file"
    set +a
    # Declarative layers (config/layers/): compose WOLF_FI_LAYERS into a
    # package list for this build. A fix in a shared layer (00-base-core,
    # 10-kernel-*, 20-de-*) reaches every edition automatically. The legacy
    # config/packages*.list stays as fallback and is kept in sync by
    # scripts/compose-edition.sh --check-all.
    if [ -n "${WOLF_FI_LAYERS:-}" ] && [ -d "$root/config/layers" ]; then
        local _layer _lf _layers_ok=1 _out
        local _files=()
        for _layer in $WOLF_FI_LAYERS; do
            _lf="$root/config/layers/$_layer/packages.list"
            if [ ! -f "$_lf" ]; then
                _layers_ok=0
                break
            fi
            _files+=("$_lf")
        done
        if [ "$_layers_ok" -eq 1 ] && [ "${#_files[@]}" -gt 0 ]; then
            _out="${WOLF_FI_WORK:-${TMPDIR:-/tmp}}/wolf-fi-edition-${ed}.list"
            mkdir -p "$(dirname "$_out")" 2>/dev/null || true
            if awk '{ sub(/#.*/, ""); if (NF) { p = $1; if (!(p in seen)) { seen[p] = 1; print p } } }' \
                "${_files[@]}" > "$_out.tmp" 2>/dev/null; then
                mv -f "$_out.tmp" "$_out"
                WOLF_FI_PACKAGES_LIST="$_out"
            fi
        fi
    fi
    if [ -z "${WOLF_FI_DESKTOP_ENV:-}" ]; then
        case "$WOLF_FI_EDITION" in
            desktop|summit|netinstall) WOLF_FI_DESKTOP_ENV="kde" ;;
            *) WOLF_FI_DESKTOP_ENV="none" ;;
        esac
    fi
    export WOLF_FI_EDITION WOLF_FI_EDITION_NAME WOLF_FI_EDITION_KIND WOLF_FI_ISO_NAME
    export WOLF_FI_DESKTOP_ENV
    export WOLF_FI_KERNEL WOLF_FI_DESKTOP WOLF_FI_SERVER WOLF_FI_LTS WOLF_FI_MAX_ISO_MB
    case "$WOLF_FI_PACKAGES_LIST" in
        /*) ;;
        *) WOLF_FI_PACKAGES_LIST="$root/$WOLF_FI_PACKAGES_LIST" ;;
    esac
    export WOLF_FI_PACKAGES_LIST
    if [ ! -f "$WOLF_FI_PACKAGES_LIST" ]; then
        echo "ERRO: lista de pacotes ausente: $WOLF_FI_PACKAGES_LIST" >&2
        return 1
    fi
    return 0
}

#!/usr/bin/env bash
# Clover GNU/Linux - edition.sh
# ---------------------------------------------------------------------------
# Loads config/editions/<edition>.env (desktop, summit, server) and exports
# the edition variables used by the build scripts:
#   CLOVER_EDITION        desktop | summit | server | netinstall | trinity | summit-trinity | openbox | summit-openbox | lite | summit-lite
#   CLOVER_EDITION_NAME   display name (Clover GNU/Linux, Clover Summit, Clover Lite Trinity, Clover Lite OpenBox...)
#   CLOVER_EDITION_KIND   Desktop | Lite | LTS | Server
#   CLOVER_DESKTOP_ENV    kde | trinity | openbox | none
#   CLOVER_ISO_NAME       ISO file name
#   CLOVER_PACKAGES_LIST  absolute path to the package list
#   CLOVER_KERNEL         backports | lts
#   CLOVER_DESKTOP        1 or 0
#   CLOVER_SERVER         1 or 0
#   CLOVER_LTS            1 or 0
#   CLOVER_MAX_ISO_MB     maximum ISO size
# The environment already set by the caller wins over the defaults.
# ---------------------------------------------------------------------------

clover_load_edition() {
    local root="$1"
    local ed="${CLOVER_EDITION:-desktop}"
    local env_file
    case "$ed" in
        desktop|summit|server|netinstall|trinity|summit-trinity|openbox|summit-openbox|lite|summit-lite) ;;
        *) echo "ERRO: edição desconhecida: $ed (use desktop, summit, server, netinstall, trinity, summit-trinity, openbox, summit-openbox, lite ou summit-lite)." >&2; return 1 ;;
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
    # Declarative layers (config/layers/): compose CLOVER_LAYERS into a
    # package list for this build. A fix in a shared layer (00-base-core,
    # 10-kernel-*, 20-de-*) reaches every edition automatically. The legacy
    # config/packages*.list stays as fallback and is kept in sync by
    # scripts/compose-edition.sh --check-all.
    if [ -n "${CLOVER_LAYERS:-}" ] && [ -d "$root/config/layers" ]; then
        local _layer _lf _layers_ok=1 _out
        local _files=()
        for _layer in $CLOVER_LAYERS; do
            _lf="$root/config/layers/$_layer/packages.list"
            if [ ! -f "$_lf" ]; then
                _layers_ok=0
                break
            fi
            _files+=("$_lf")
        done
        if [ "$_layers_ok" -eq 1 ] && [ "${#_files[@]}" -gt 0 ]; then
            _out="${CLOVER_WORK:-${TMPDIR:-/tmp}}/clover-edition-${ed}.list"
            mkdir -p "$(dirname "$_out")" 2>/dev/null || true
            if awk '{ sub(/#.*/, ""); if (NF) { p = $1; if (!(p in seen)) { seen[p] = 1; print p } } }' \
                "${_files[@]}" > "$_out.tmp" 2>/dev/null; then
                mv -f "$_out.tmp" "$_out"
                CLOVER_PACKAGES_LIST="$_out"
            fi
        fi
    fi
    if [ -z "${CLOVER_DESKTOP_ENV:-}" ]; then
        case "$CLOVER_EDITION" in
            desktop|summit) CLOVER_DESKTOP_ENV="kde" ;;
            trinity|summit-trinity) CLOVER_DESKTOP_ENV="trinity" ;;
            openbox|summit-openbox) CLOVER_DESKTOP_ENV="openbox" ;;
            lite|summit-lite) CLOVER_DESKTOP_ENV="trinity" ;;
            *) CLOVER_DESKTOP_ENV="none" ;;
        esac
    fi
    export CLOVER_EDITION CLOVER_EDITION_NAME CLOVER_EDITION_KIND CLOVER_ISO_NAME
    export CLOVER_DESKTOP_ENV
    export CLOVER_KERNEL CLOVER_DESKTOP CLOVER_SERVER CLOVER_LTS CLOVER_MAX_ISO_MB
    case "$CLOVER_PACKAGES_LIST" in
        /*) ;;
        *) CLOVER_PACKAGES_LIST="$root/$CLOVER_PACKAGES_LIST" ;;
    esac
    export CLOVER_PACKAGES_LIST
    if [ ! -f "$CLOVER_PACKAGES_LIST" ]; then
        echo "ERRO: lista de pacotes ausente: $CLOVER_PACKAGES_LIST" >&2
        return 1
    fi
    return 0
}

# shellcheck shell=bash
# Wolf-Fi OS - libwolf_fi.sh
# ---------------------------------------------------------------------------
# Shared shell library for the Wolf-Fi tools. Source it from a script:
#   . /usr/lib/wolf-fi/libwolf_fi.sh
#
# Provides:
#   - structured logging (text or JSON lines, /var/log/wolf-fi or fallback)
#   - POSIX exit codes (wolf_fi_exit_*)
#   - root check and safe privilege wrapper (pkexec/sudo)
#   - init detection (sysvinit | runit | unknown), init-freedom safe
#   - edition/profile detection (desktop | summit | server | trinity |
#     openbox | netinstall ...) and sober/fun output policy
#   - common argument parsing (--dry-run, --text, --json, --quiet, --fun,
#     --no-color) and JSON escaping
#   - ASCII logo banner from wolf-fi-ascii.txt (only when fun mode is allowed)
#
# The library never calls systemctl and never requires systemd.
# Compatible with bash 4+ and works under `set -u`.
# ---------------------------------------------------------------------------

WOLF_FI_LIB_VERSION="1.0.0"
WOLF_FI_VERSION="${WOLF_FI_VERSION:-26.12.40}"

# POSIX-ish exit codes used by every Wolf-Fi tool.
WOLF_FI_EXIT_OK=0
WOLF_FI_EXIT_FAIL=1
WOLF_FI_EXIT_USAGE=2
WOLF_FI_EXIT_PERM=4
WOLF_FI_EXIT_NOTFOUND=127

: "${WOLF_FI_LOG_DIR:=/var/log/wolf-fi}"
: "${WOLF_FI_LANG:=}"

# Output mode flags (set by wolf_fi_parse_common_args or the caller).
: "${WOLF_FI_JSON:=0}"
: "${WOLF_FI_DRY_RUN:=0}"
: "${WOLF_FI_TEXT:=0}"
: "${WOLF_FI_QUIET:=0}"
: "${WOLF_FI_FUN:=0}"
: "${WOLF_FI_NO_FUN:=0}"
: "${WOLF_FI_NO_COLOR:=0}"

wolf_fi_have() {
    command -v "$1" >/dev/null 2>&1
}

wolf_fi_is_root() {
    [ "$(id -u)" -eq 0 ]
}

wolf_fi_detect_init() {
    local comm=""
    if [ -r /proc/1/comm ]; then
        comm="$(tr -d '[:space:]' < /proc/1/comm 2>/dev/null || true)"
    fi
    # Also honor the boot parameter selected by wolf-fi-init (runit optional).
    if grep -qE 'init=/sbin/runit-init' /proc/cmdline 2>/dev/null; then
        printf 'runit\n'
        return 0
    fi
    case "$comm" in
        runit|runit-init) printf 'runit\n' ;;
        init|sysvinit)    printf 'sysvinit\n' ;;
        *)                printf 'unknown\n' ;;
    esac
}

wolf_fi_detect_profile() {
    if [ -n "${WOLF_FI_PROFILE:-}" ]; then
        printf '%s\n' "$WOLF_FI_PROFILE"
        return 0
    fi
    if [ -n "${WOLF_FI_EDITION:-}" ]; then
        case "$WOLF_FI_EDITION" in
            summit|trinity|openbox) printf '%s\n' "$WOLF_FI_EDITION"; return 0 ;;
            server)                 printf 'server\n'; return 0 ;;
            netinstall)             printf 'netinstall\n'; return 0 ;;
            desktop|summit-trinity|summit-openbox) printf 'desktop\n'; return 0 ;;
        esac
    fi
    local file line hints=""
    for file in /etc/wolf-fi-release /etc/os-release /etc/wolf-fi/edition; do
        [ -r "$file" ] || continue
        line="$(tr '[:upper:]' '[:lower:]' < "$file" 2>/dev/null || true)"
        hints="$hints $line"
        grep -qi 'server' /dev/null 2>/dev/null || true
    done
    case "$hints" in
        *summit*) printf 'summit\n' ;;
        *server*) printf 'server\n' ;;
        *netinstall*) printf 'netinstall\n' ;;
        *) printf 'desktop\n' ;;
    esac
}

wolf_fi_detect_edition() {
    if [ -n "${WOLF_FI_EDITION:-}" ]; then
        printf '%s\n' "$WOLF_FI_EDITION"
        return 0
    fi
    local val=""
    if [ -r /etc/wolf-fi-release ]; then
        val="$(sed -n 's/^WOLF_FI_EDITION="\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' /etc/wolf-fi-release 2>/dev/null | head -n 1)"
    fi
    if [ -z "$val" ] && [ -r /etc/wolf-fi/edition ]; then
        val="$(tr -d '[:space:]' < /etc/wolf-fi/edition 2>/dev/null || true)"
    fi
    if [ -z "$val" ]; then
        val="$(wolf_fi_detect_profile)"
    fi
    printf '%s\n' "$val"
}

# Fun (ASCII art + colors) is only for interactive Desktop use. Summit, Server
# and any machine-readable/quiet mode stay strictly sober.
wolf_fi_fun_allowed() {
    [ "$WOLF_FI_NO_FUN" = "1" ] && return 1
    [ "$WOLF_FI_JSON" = "0" ] || return 1
    [ "$WOLF_FI_QUIET" = "0" ] || return 1
    [ "$WOLF_FI_TEXT" = "0" ] || return 1
    case "$(wolf_fi_detect_profile)" in
        desktop) ;;
        *) return 1 ;;
    esac
    [ "${WOLF_FI_FORCE_FUN:-0}" = "1" ] && return 0
    [ "$WOLF_FI_FUN" = "1" ] && return 0
    [ -t 1 ] || return 1
    return 0
}

wolf_fi_lang() {
    local lang="${WOLF_FI_LANG:-}" cfg="${XDG_CONFIG_HOME:-${HOME:-/tmp}/.config}/wolf-fi/language"
    [ -n "$lang" ] || lang="$(cat "$cfg" 2>/dev/null || true)"
    if [ -z "$lang" ]; then
        lang="${LC_ALL:-${LC_MESSAGES:-${LANG:-en}}}"
    fi
    printf '%s\n' "${lang%%:*}"
}

# Tiny gettext-friendly helper: returns the translation catalog entry when
# gettext is available, otherwise falls back to the supplied English or
# Portuguese text (same behaviour used by all Wolf-Fi tools).
wolf_fi_t() {
    local en="$1" pt="${2:-$1}" lang
    lang="$(wolf_fi_lang | tr '[:upper:]' '[:lower:]')"
    if command -v gettext >/dev/null 2>&1 && [ -d /usr/share/locale ]; then
        local translated
        translated="$(LANGUAGE="$(wolf_fi_lang)" TEXTDOMAIN=wolf-fi gettext -s "$en" 2>/dev/null || true)"
        if [ -n "$translated" ] && [ "$translated" != "$en" ]; then
            printf '%s' "$translated"
            return 0
        fi
    fi
    case "$lang" in
        pt*) printf '%s' "$pt" ;;
        *)   printf '%s' "$en" ;;
    esac
}

wolf_fi_color() {
    local code="$1" text="$2"
    if [ "$WOLF_FI_NO_COLOR" = "1" ] || [ "$WOLF_FI_JSON" = "1" ] || [ ! -t 1 ]; then
        printf '%s' "$text"
    else
        printf '\033[%sm%s\033[0m' "$code" "$text"
    fi
}

wolf_fi_logo_file() {
    local cand
    for cand in /usr/share/wolf-fi/wolf-fi-ascii.txt "${WOLF_FI_LOGO_FILE:-}"; do
        [ -n "$cand" ] && [ -r "$cand" ] && { printf '%s\n' "$cand"; return 0; }
    done
    return 1
}

wolf_fi_print_logo() {
    wolf_fi_fun_allowed || return 0
    local file
    if file="$(wolf_fi_logo_file)"; then
        cat "$file"
        printf '\n'
    else
        wolf_fi_color "1;32" "  WOLF_FI GNU/Linux"
        printf '\n'
    fi
}

wolf_fi_json_escape() {
    local s="$1"
    s="${s//\\/\\\\}"
    s="${s//\"/\\\"}"
    s="${s//$'\n'/\\n}"
    s="${s//$'\r'/\\r}"
    s="${s//$'\t'/\\t}"
    printf '%s' "$s"
}

# Resolve the log directory. Prefers /var/log/wolf-fi; falls back to the user
# state directory so non-root tools never fail on logging.
wolf_fi_log_dir() {
    if [ -d "$WOLF_FI_LOG_DIR" ]; then
        if [ -w "$WOLF_FI_LOG_DIR" ]; then
            printf '%s\n' "$WOLF_FI_LOG_DIR"
            return 0
        fi
    elif mkdir -p "$WOLF_FI_LOG_DIR" 2>/dev/null; then
        printf '%s\n' "$WOLF_FI_LOG_DIR"
        return 0
    fi
    local fallback="${XDG_STATE_HOME:-${HOME:-/tmp}/.local/state}/wolf-fi/log"
    mkdir -p "$fallback" 2>/dev/null || fallback="/tmp/wolf-fi-log-$(id -u)"
    mkdir -p "$fallback" 2>/dev/null || true
    printf '%s\n' "$fallback"
}

wolf_fi_log() {
    local level="${1:-info}" message="${2:-}" tool="${WOLF_FI_TOOL_NAME:-$(basename "${0:-wolf-fi}")}"
    shift 2 2>/dev/null || true
    local dir file ts line
    if [ "$level" = "debug" ] && [ "${WOLF_FI_DEBUG:-0}" != "1" ]; then
        return 0
    fi
    dir="$(wolf_fi_log_dir)"
    file="$dir/wolf-fi.log"
    ts="$(date -u +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date 2>/dev/null || printf 'unknown')"
    line="$(printf '{"ts":"%s","level":"%s","tool":"%s","pid":%s,"message":"%s"}' \
        "$ts" "$level" "$(wolf_fi_json_escape "$tool")" "$$" "$(wolf_fi_json_escape "$message")")"
    printf '%s\n' "$line" >> "$file" 2>/dev/null || true
    if [ "$WOLF_FI_JSON" = "1" ]; then
        return 0
    fi
    if [ "$WOLF_FI_QUIET" = "1" ] && [ "$level" != "error" ]; then
        return 0
    fi
    case "$level" in
        error) printf '%s %s\n' "$(wolf_fi_color '1;31' '[wolf-fi] erro:')" "$message" >&2 ;;
        warn)  printf '%s %s\n' "$(wolf_fi_color '1;33' '[wolf-fi] aviso:')" "$message" >&2 ;;
        debug) printf '%s %s\n' "$(wolf_fi_color '0;36' '[wolf-fi] debug:')" "$message" >&2 ;;
        *)     printf '%s %s\n' "$(wolf_fi_color '1;34' '[wolf-fi]')" "$message" ;;
    esac
}

wolf_fi_info()  { wolf_fi_log info  "$*"; }
wolf_fi_warn()  { wolf_fi_log warn  "$*"; }
wolf_fi_error() { wolf_fi_log error "$*"; }
wolf_fi_debug() { wolf_fi_log debug "$*"; }

wolf_fi_die() {
    local code="${2:-$WOLF_FI_EXIT_FAIL}"
    wolf_fi_error "${1:-erro}"
    exit "$code"
}

wolf_fi_require_root() {
    if wolf_fi_is_root; then
        return 0
    fi
    wolf_fi_error "esta operacao precisa de root (use sudo ou pkexec)."
    return "$WOLF_FI_EXIT_PERM"
}

# Run a command as root only when needed: direct if root, otherwise pkexec
# (preferred, GUI friendly) or sudo. Always uses argv arrays, never a shell.
wolf_fi_run_privileged() {
    if [ "$WOLF_FI_DRY_RUN" = "1" ]; then
        printf '%s\n' "$*"
        return 0
    fi
    if wolf_fi_is_root; then
        "$@"
        return $?
    fi
    if wolf_fi_have pkexec && [ "${WOLF_FI_NO_PKEXEC:-0}" != "1" ]; then
        pkexec "$@"
        return $?
    fi
    if wolf_fi_have sudo; then
        sudo "$@"
        return $?
    fi
    wolf_fi_error "sem pkexec ou sudo para elevar privilegios."
    return "$WOLF_FI_EXIT_PERM"
}

# Parse common flags from the positional arguments using nameref-friendly
# global arrays. Call as: wolf_fi_parse_common_args "$@"; then use REST_ARGS.
# Recognized: --dry-run --text --json --quiet/-q --fun --no-color.
wolf_fi_parse_common_args() {
    REST_ARGS=()
    while [ "$#" -gt 0 ]; do
        case "$1" in
            --dry-run)  WOLF_FI_DRY_RUN=1 ;;
            --text)     WOLF_FI_TEXT=1 ;;
            --json)     WOLF_FI_JSON=1 ;;
            --quiet|-q) WOLF_FI_QUIET=1 ;;
            --fun)      WOLF_FI_FUN=1 ;;
            --no-fun)   WOLF_FI_NO_FUN=1 ;;
            --no-color) WOLF_FI_NO_COLOR=1 ;;
            --)         shift; while [ "$#" -gt 0 ]; do REST_ARGS+=("$1"); shift; done; break ;;
            *)          REST_ARGS+=("$1") ;;
        esac
        shift
    done
    export WOLF_FI_JSON WOLF_FI_DRY_RUN WOLF_FI_TEXT WOLF_FI_QUIET WOLF_FI_FUN WOLF_FI_NO_FUN WOLF_FI_NO_COLOR
}

# Emit a JSON envelope for a tool result in a portable way.
wolf_fi_json_result() {
    local ok="$1" tool="$2" code="$3" out="${4:-}"
    printf '{"ok":%s,"tool":"%s","exit_code":%s,"output":"%s"}\n' \
        "$ok" "$(wolf_fi_json_escape "$tool")" "$code" "$(wolf_fi_json_escape "$out")"
}

export WOLF_FI_LIB_VERSION WOLF_FI_VERSION

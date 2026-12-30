# shellcheck shell=bash
# Clover GNU/Linux - libclover.sh
# ---------------------------------------------------------------------------
# Shared shell library for the Clover tools. Source it from a script:
#   . /usr/lib/clover/libclover.sh
#
# Provides:
#   - structured logging (text or JSON lines, /var/log/clover or fallback)
#   - POSIX exit codes (clover_exit_*)
#   - root check and safe privilege wrapper (pkexec/sudo)
#   - init detection (sysvinit | runit | unknown), init-freedom safe
#   - edition/profile detection (desktop | summit | server | trinity |
#     openbox | netinstall ...) and sober/fun output policy
#   - common argument parsing (--dry-run, --text, --json, --quiet, --fun,
#     --no-color) and JSON escaping
#   - ASCII logo banner from clover-logo.txt (only when fun mode is allowed)
#
# The library never calls systemctl and never requires systemd.
# Compatible with bash 4+ and works under `set -u`.
# ---------------------------------------------------------------------------

CLOVER_LIB_VERSION="1.0.0"
CLOVER_VERSION="${CLOVER_VERSION:-26.12.40}"

# POSIX-ish exit codes used by every Clover tool.
CLOVER_EXIT_OK=0
CLOVER_EXIT_FAIL=1
CLOVER_EXIT_USAGE=2
CLOVER_EXIT_PERM=4
CLOVER_EXIT_NOTFOUND=127

: "${CLOVER_LOG_DIR:=/var/log/clover}"
: "${CLOVER_LANG:=}"

# Output mode flags (set by clover_parse_common_args or the caller).
: "${CLOVER_JSON:=0}"
: "${CLOVER_DRY_RUN:=0}"
: "${CLOVER_TEXT:=0}"
: "${CLOVER_QUIET:=0}"
: "${CLOVER_FUN:=0}"
: "${CLOVER_NO_FUN:=0}"
: "${CLOVER_NO_COLOR:=0}"

clover_have() {
    command -v "$1" >/dev/null 2>&1
}

clover_is_root() {
    [ "$(id -u)" -eq 0 ]
}

clover_detect_init() {
    local comm=""
    if [ -r /proc/1/comm ]; then
        comm="$(tr -d '[:space:]' < /proc/1/comm 2>/dev/null || true)"
    fi
    # Also honor the boot parameter selected by clover-init (runit optional).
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

clover_detect_profile() {
    if [ -n "${CLOVER_PROFILE:-}" ]; then
        printf '%s\n' "$CLOVER_PROFILE"
        return 0
    fi
    if [ -n "${CLOVER_EDITION:-}" ]; then
        case "$CLOVER_EDITION" in
            summit|trinity|openbox) printf '%s\n' "$CLOVER_EDITION"; return 0 ;;
            server)                 printf 'server\n'; return 0 ;;
            netinstall)             printf 'netinstall\n'; return 0 ;;
            desktop|summit-trinity|summit-openbox) printf 'desktop\n'; return 0 ;;
        esac
    fi
    local file line hints=""
    for file in /etc/clover-release /etc/os-release /etc/clover/edition; do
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

clover_detect_edition() {
    if [ -n "${CLOVER_EDITION:-}" ]; then
        printf '%s\n' "$CLOVER_EDITION"
        return 0
    fi
    local val=""
    if [ -r /etc/clover-release ]; then
        val="$(sed -n 's/^CLOVER_EDITION="\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' /etc/clover-release 2>/dev/null | head -n 1)"
    fi
    if [ -z "$val" ] && [ -r /etc/clover/edition ]; then
        val="$(tr -d '[:space:]' < /etc/clover/edition 2>/dev/null || true)"
    fi
    if [ -z "$val" ]; then
        val="$(clover_detect_profile)"
    fi
    printf '%s\n' "$val"
}

# Fun (ASCII art + colors) is only for interactive Desktop use. Summit, Server
# and any machine-readable/quiet mode stay strictly sober.
clover_fun_allowed() {
    [ "$CLOVER_NO_FUN" = "1" ] && return 1
    [ "$CLOVER_JSON" = "0" ] || return 1
    [ "$CLOVER_QUIET" = "0" ] || return 1
    [ "$CLOVER_TEXT" = "0" ] || return 1
    case "$(clover_detect_profile)" in
        desktop) ;;
        *) return 1 ;;
    esac
    [ "${CLOVER_FORCE_FUN:-0}" = "1" ] && return 0
    [ "$CLOVER_FUN" = "1" ] && return 0
    [ -t 1 ] || return 1
    return 0
}

clover_lang() {
    local lang="${CLOVER_LANG:-}" cfg="${XDG_CONFIG_HOME:-${HOME:-/tmp}/.config}/clover/language"
    [ -n "$lang" ] || lang="$(cat "$cfg" 2>/dev/null || true)"
    if [ -z "$lang" ]; then
        lang="${LC_ALL:-${LC_MESSAGES:-${LANG:-en}}}"
    fi
    printf '%s\n' "${lang%%:*}"
}

# Tiny gettext-friendly helper: returns the translation catalog entry when
# gettext is available, otherwise falls back to the supplied English or
# Portuguese text (same behaviour used by all Clover tools).
clover_t() {
    local en="$1" pt="${2:-$1}" lang
    lang="$(clover_lang | tr '[:upper:]' '[:lower:]')"
    if command -v gettext >/dev/null 2>&1 && [ -d /usr/share/locale ]; then
        local translated
        translated="$(LANGUAGE="$(clover_lang)" TEXTDOMAIN=clover gettext -s "$en" 2>/dev/null || true)"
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

clover_color() {
    local code="$1" text="$2"
    if [ "$CLOVER_NO_COLOR" = "1" ] || [ "$CLOVER_JSON" = "1" ] || [ ! -t 1 ]; then
        printf '%s' "$text"
    else
        printf '\033[%sm%s\033[0m' "$code" "$text"
    fi
}

clover_logo_file() {
    local cand
    for cand in /usr/share/clover/clover-logo.txt "${CLOVER_LOGO_FILE:-}"; do
        [ -n "$cand" ] && [ -r "$cand" ] && { printf '%s\n' "$cand"; return 0; }
    done
    return 1
}

clover_print_logo() {
    clover_fun_allowed || return 0
    local file
    if file="$(clover_logo_file)"; then
        cat "$file"
        printf '\n'
    else
        clover_color "1;32" "  CLOVER GNU/Linux"
        printf '\n'
    fi
}

clover_json_escape() {
    local s="$1"
    s="${s//\\/\\\\}"
    s="${s//\"/\\\"}"
    s="${s//$'\n'/\\n}"
    s="${s//$'\r'/\\r}"
    s="${s//$'\t'/\\t}"
    printf '%s' "$s"
}

# Resolve the log directory. Prefers /var/log/clover; falls back to the user
# state directory so non-root tools never fail on logging.
clover_log_dir() {
    if [ -d "$CLOVER_LOG_DIR" ]; then
        if [ -w "$CLOVER_LOG_DIR" ]; then
            printf '%s\n' "$CLOVER_LOG_DIR"
            return 0
        fi
    elif mkdir -p "$CLOVER_LOG_DIR" 2>/dev/null; then
        printf '%s\n' "$CLOVER_LOG_DIR"
        return 0
    fi
    local fallback="${XDG_STATE_HOME:-${HOME:-/tmp}/.local/state}/clover/log"
    mkdir -p "$fallback" 2>/dev/null || fallback="/tmp/clover-log-$(id -u)"
    mkdir -p "$fallback" 2>/dev/null || true
    printf '%s\n' "$fallback"
}

clover_log() {
    local level="${1:-info}" message="${2:-}" tool="${CLOVER_TOOL_NAME:-$(basename "${0:-clover}")}"
    shift 2 2>/dev/null || true
    local dir file ts line
    if [ "$level" = "debug" ] && [ "${CLOVER_DEBUG:-0}" != "1" ]; then
        return 0
    fi
    dir="$(clover_log_dir)"
    file="$dir/clover.log"
    ts="$(date -u +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date 2>/dev/null || printf 'unknown')"
    line="$(printf '{"ts":"%s","level":"%s","tool":"%s","pid":%s,"message":"%s"}' \
        "$ts" "$level" "$(clover_json_escape "$tool")" "$$" "$(clover_json_escape "$message")")"
    printf '%s\n' "$line" >> "$file" 2>/dev/null || true
    if [ "$CLOVER_JSON" = "1" ]; then
        return 0
    fi
    if [ "$CLOVER_QUIET" = "1" ] && [ "$level" != "error" ]; then
        return 0
    fi
    case "$level" in
        error) printf '%s %s\n' "$(clover_color '1;31' '[clover] erro:')" "$message" >&2 ;;
        warn)  printf '%s %s\n' "$(clover_color '1;33' '[clover] aviso:')" "$message" >&2 ;;
        debug) printf '%s %s\n' "$(clover_color '0;36' '[clover] debug:')" "$message" >&2 ;;
        *)     printf '%s %s\n' "$(clover_color '1;34' '[clover]')" "$message" ;;
    esac
}

clover_info()  { clover_log info  "$*"; }
clover_warn()  { clover_log warn  "$*"; }
clover_error() { clover_log error "$*"; }
clover_debug() { clover_log debug "$*"; }

clover_die() {
    local code="${2:-$CLOVER_EXIT_FAIL}"
    clover_error "${1:-erro}"
    exit "$code"
}

clover_require_root() {
    if clover_is_root; then
        return 0
    fi
    clover_error "esta operacao precisa de root (use sudo ou pkexec)."
    return "$CLOVER_EXIT_PERM"
}

# Run a command as root only when needed: direct if root, otherwise pkexec
# (preferred, GUI friendly) or sudo. Always uses argv arrays, never a shell.
clover_run_privileged() {
    if [ "$CLOVER_DRY_RUN" = "1" ]; then
        printf '%s\n' "$*"
        return 0
    fi
    if clover_is_root; then
        "$@"
        return $?
    fi
    if clover_have pkexec && [ "${CLOVER_NO_PKEXEC:-0}" != "1" ]; then
        pkexec "$@"
        return $?
    fi
    if clover_have sudo; then
        sudo "$@"
        return $?
    fi
    clover_error "sem pkexec ou sudo para elevar privilegios."
    return "$CLOVER_EXIT_PERM"
}

# Parse common flags from the positional arguments using nameref-friendly
# global arrays. Call as: clover_parse_common_args "$@"; then use REST_ARGS.
# Recognized: --dry-run --text --json --quiet/-q --fun --no-color.
clover_parse_common_args() {
    REST_ARGS=()
    while [ "$#" -gt 0 ]; do
        case "$1" in
            --dry-run)  CLOVER_DRY_RUN=1 ;;
            --text)     CLOVER_TEXT=1 ;;
            --json)     CLOVER_JSON=1 ;;
            --quiet|-q) CLOVER_QUIET=1 ;;
            --fun)      CLOVER_FUN=1 ;;
            --no-fun)   CLOVER_NO_FUN=1 ;;
            --no-color) CLOVER_NO_COLOR=1 ;;
            --)         shift; while [ "$#" -gt 0 ]; do REST_ARGS+=("$1"); shift; done; break ;;
            *)          REST_ARGS+=("$1") ;;
        esac
        shift
    done
    export CLOVER_JSON CLOVER_DRY_RUN CLOVER_TEXT CLOVER_QUIET CLOVER_FUN CLOVER_NO_FUN CLOVER_NO_COLOR
}

# Emit a JSON envelope for a tool result in a portable way.
clover_json_result() {
    local ok="$1" tool="$2" code="$3" out="${4:-}"
    printf '{"ok":%s,"tool":"%s","exit_code":%s,"output":"%s"}\n' \
        "$ok" "$(clover_json_escape "$tool")" "$code" "$(clover_json_escape "$out")"
}

export CLOVER_LIB_VERSION CLOVER_VERSION

# shellcheck shell=bash
# ==============================================================================
# lib/common.sh - Mensajes, logs, confirmaciones y ejecución de comandos
# ==============================================================================

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
    C_RED=$'\e[31m'; C_GREEN=$'\e[32m'; C_YELLOW=$'\e[33m'
    C_BLUE=$'\e[34m'; C_CYAN=$'\e[36m'; C_BOLD=$'\e[1m'; C_OFF=$'\e[0m'
else
    C_RED=''; C_GREEN=''; C_YELLOW=''; C_BLUE=''; C_CYAN=''; C_BOLD=''; C_OFF=''
fi

LOG_FILE="${LOG_FILE:-/dev/null}"

log()     { printf '[%(%F %T)T] [%s] %s\n' -1 "${CUR_COMP:-main}" "$*" >> "$LOG_FILE"; }
info()    { printf '%s  ·%s %s\n' "$C_BLUE" "$C_OFF" "$*"; log "INFO  $*"; }
ok()      { printf '%s  ✓%s %s\n' "$C_GREEN" "$C_OFF" "$*"; log "OK    $*"; }
warn()    { printf '%s  ⚠ %s%s\n' "$C_YELLOW" "$*" "$C_OFF" >&2; log "WARN  $*"; }
error()   { printf '%s  ✗ %s%s\n' "$C_RED" "$*" "$C_OFF" >&2; log "ERROR $*"; }
title()   { printf '\n%s%s== %s ==%s\n' "$C_BOLD" "$C_CYAN" "$*" "$C_OFF"; log "===== $*"; }
sim()     { printf '%s  [simulación]%s %s\n' "$C_CYAN" "$C_OFF" "$*"; log "DRY   $*"; }
die()     { error "$*"; exit 1; }

is_dry()  { [[ "${DRY_RUN:-0}" == 1 ]]; }
has()     { command -v "$1" >/dev/null 2>&1; }

# confirm "pregunta" -> 0 si el usuario acepta. Con --yes responde que sí.
# Sin terminal interactiva y sin --yes responde que no: nunca se asume permiso.
confirm() {
    [[ "${ASSUME_YES:-0}" == 1 ]] && return 0
    [[ -t 0 ]] || { warn "Sin terminal interactiva; usa --yes para aceptar: $1"; return 1; }
    local reply
    read -r -p "  $1 [s/N] " reply
    [[ "$reply" =~ ^[SsYy]$ ]]
}

# run "descripción" comando args...
# Ejecuta sin eval, con la salida al log. Devuelve el código real del comando.
run() {
    local desc="$1" rc=0 from why; shift
    if is_dry; then sim "$desc: $*"; return 0; fi
    info "$desc..."
    log "CMD   $*"
    from=$(wc -c < "$LOG_FILE" 2>/dev/null) || from=0
    "$@" >> "$LOG_FILE" 2>&1 < /dev/null || rc=$?
    if (( rc != 0 )); then
        error "$desc falló (código $rc). Detalles: $LOG_FILE"
        # El motivo, a la vista: «E:» es de APT y «Err:» una descarga fallida
        why=$(tail -c "+$((from + 1))" "$LOG_FILE" 2>/dev/null | grep -aE '^(E:|Err:|dpkg: error|error:|fatal:)' | tail -n 3) || why=""
        if [[ -n "$why" ]]; then printf '      %s\n' "${why//$'\n'/$'\n'      }" >&2; fi
        return "$rc"
    fi
}

# as_root comando args... : único punto del proyecto que usa sudo.
as_root() {
    if [[ "${NO_ROOT:-0}" == 1 ]]; then
        error "Se necesita root y se indicó --no-root: $*"
        return 1
    fi
    sudo -- "$@"
}

# Pide la contraseña en primer plano, antes de que run() redirija la salida.
need_root() {
    is_dry && return 0
    if [[ "${NO_ROOT:-0}" == 1 ]]; then
        error "Este paso necesita root y se indicó --no-root"
        return 1
    fi
    has sudo || { error "sudo no está instalado"; return 1; }
    sudo -v || { error "No se obtuvo permiso de sudo"; return 1; }
}

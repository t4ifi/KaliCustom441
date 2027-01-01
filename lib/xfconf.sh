# shellcheck shell=bash
# ==============================================================================
# lib/xfconf.sh - Cambios puntuales en XFCE mediante xfconf
#
# Nunca se copian ni editan los XML de ~/.config/xfce4/xfconf: xfconfd los tiene
# en memoria y los sobrescribe. Cada propiedad se cambia por separado y su valor
# anterior (con su tipo exacto, en formato GVariant) queda registrado.
# ==============================================================================

_xf_call() {
    local method="$1"; shift
    LC_ALL=C gdbus call --session --dest org.xfce.Xfconf --object-path /org/xfce/Xfconf \
        --method "org.xfce.Xfconf.$method" "$@" 2>> "$LOG_FILE"
}

xf_exists() { [[ "$(_xf_call PropertyExists "$1" "$2")" == "(true,)" ]]; }

# Valor con tipo: (<'texto'>,) -> <'texto'>. Devuelve 1 si no existe.
xf_get_variant() {
    local out
    xf_exists "$1" "$2" || return 1
    out=$(_xf_call GetProperty "$1" "$2") || return 1
    out="${out#(}"
    printf '%s' "${out%,)}"
}

# Valor legible (una línea por elemento si es una lista)
xf_get() {
    local out
    out=$(LC_ALL=C xfconf-query -c "$1" -p "$2" 2>/dev/null) || return 1
    if [[ "$out" == "Value is an array with "* ]]; then
        out=$(tail -n +3 <<< "$out")
    fi
    printf '%s' "$out"
}

xf_restore() {
    if [[ "$3" == absent ]]; then
        xf_exists "$1" "$2" || return 0
        LC_ALL=C xfconf-query -c "$1" -p "$2" -r 2>> "$LOG_FILE"
    else
        _xf_call SetProperty "$1" "$2" "$3" >/dev/null
    fi
}

_xf_record() {
    local value
    value=$(xf_get_variant "$1" "$2") || value=absent
    _record_seq
    _record xfconf "$1|$2" "$value"
}

# xf_set canal propiedad tipo valor
xf_set() {
    local ch="$1" prop="$2" type="$3" value="$4" cur
    if cur=$(xf_get "$ch" "$prop"); then
        [[ "$cur" == "$value" ]] && { log "Sin cambios: $ch $prop"; return 0; }
        # xfconf-query muestra los decimales con seis cifras
        [[ "$type" == double && "$cur" == "$(LC_ALL=C printf '%.6f' "$value")" ]] && return 0
    fi
    if is_dry; then sim "xfconf $ch $prop = $value (ahora: ${cur:-sin definir})"; return 0; fi
    _xf_record "$ch" "$prop" || return 1
    # LC_ALL=C: con coma decimal (es_ES) los valores «double» se leerían mal.
    # -n hace falta en xfconf antiguo para crear la propiedad.
    LC_ALL=C xfconf-query -c "$ch" -p "$prop" -n -t "$type" -s "$value" >> "$LOG_FILE" 2>&1 ||
    LC_ALL=C xfconf-query -c "$ch" -p "$prop" -t "$type" -s "$value" >> "$LOG_FILE" 2>&1 || {
        error "No se pudo fijar $ch $prop"; return 1
    }
    log "XFCONF $ch $prop = $value"
}

# xf_set_array canal propiedad tipo valor...
xf_set_array() {
    local ch="$1" prop="$2" type="$3" v args=() want cur
    shift 3
    want=$(for v in "$@"; do
        if [[ "$type" == double ]]; then LC_ALL=C printf '%.6f\n' "$v"; else printf '%s\n' "$v"; fi
    done)
    if cur=$(xf_get "$ch" "$prop") && [[ "$cur" == "$want" ]]; then log "Sin cambios: $ch $prop"; return 0; fi
    if is_dry; then sim "xfconf $ch $prop = [$*]"; return 0; fi
    _xf_record "$ch" "$prop" || return 1
    for v in "$@"; do args+=(-t "$type" -s "$v"); done
    LC_ALL=C xfconf-query -c "$ch" -p "$prop" -n -a "${args[@]}" >> "$LOG_FILE" 2>&1 ||
    LC_ALL=C xfconf-query -c "$ch" -p "$prop" -a "${args[@]}" >> "$LOG_FILE" 2>&1 || {
        error "No se pudo fijar $ch $prop"; return 1
    }
    log "XFCONF $ch $prop = [$*]"
}

xf_reset() {
    xf_exists "$1" "$2" || return 0
    if is_dry; then sim "quitar $1 $2"; return 0; fi
    _xf_record "$1" "$2" || return 1
    LC_ALL=C xfconf-query -c "$1" -p "$2" -r >> "$LOG_FILE" 2>&1
}

need_xfconf() {
    have_xfconf && return 0
    if is_dry; then warn "xfconf no responde: en una instalación real este paso fallaría"; return 0; fi
    error "xfconf no responde. Ejecuta el instalador desde una terminal dentro de XFCE"
    return 1
}

# --- Panel --------------------------------------------------------------------
# El panel reescribe su configuración al cerrarse, así que se cierra de forma
# ordenada, se cambia la configuración y se vuelve a abrir.

panel_stop() {
    pgrep -u "$UID" -x xfce4-panel >/dev/null || return 0
    xfce4-panel --quit >> "$LOG_FILE" 2>&1 || true
    local i
    for i in {1..50}; do
        pgrep -u "$UID" -x xfce4-panel >/dev/null || return 0
        sleep 0.1
    done
    error "El panel no se cerró"
    return 1
}

panel_start() {
    [[ -n "${DISPLAY:-}" ]] || { warn "Sin DISPLAY: el panel se iniciará en la próxima sesión"; return 0; }
    pgrep -u "$UID" -x xfce4-panel >/dev/null && return 0
    setsid -f xfce4-panel >/dev/null 2>&1 < /dev/null 9>&- || true
    sleep 3
    pgrep -u "$UID" -x xfce4-panel >/dev/null || { error "El panel no arrancó"; return 1; }
}

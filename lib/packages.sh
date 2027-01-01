# shellcheck shell=bash
# ==============================================================================
# lib/packages.sh - Paquetes APT y código de terceros fijado a un commit
# ==============================================================================

pkg_installed() { [[ "$(dpkg-query -W -f='${db:Status-Abbrev}' "$1" 2>/dev/null)" == ii* ]]; }

pkg_available() {
    local c; c=$(LC_ALL=C apt-cache policy "$1" 2>/dev/null | awk '/Candidate:/ {print $2}')
    [[ -n "$c" && "$c" != "(none)" ]]
}

_apt_update_once() {
    [[ -n "$RUN_DIR" && -e "$RUN_DIR/.apt-updated" ]] && return 0
    run "Actualizar la lista de paquetes" sudo apt-get update ||
        warn "apt-get update falló; sigo con la lista actual"
    touch "$RUN_DIR/.apt-updated"
}

# apt_ensure [--optional] paquete|alternativa ...
# Instala solo lo que falta. «a|b» elige el primero disponible. Los paquetes que
# no existan no bloquean a los demás: si son obligatorios devuelve error al final.
APT_ALLOW_REMOVE=""
apt_ensure() {
    local optional=0 spec alt missing=() want=() unknown=() found removed p
    [[ "${1:-}" == --optional ]] && { optional=1; shift; }

    for spec in "$@"; do
        found=0
        for alt in ${spec//|/ }; do pkg_installed "$alt" && { found=1; break; }; done
        (( found )) || missing+=("$spec")
    done
    (( ${#missing[@]} )) || { log "Paquetes ya instalados: $*"; return 0; }

    if is_dry; then sim "instalar paquetes: ${missing[*]}"; return 0; fi
    if [[ "${NO_ROOT:-0}" == 1 ]]; then
        (( optional )) && { warn "Paquetes opcionales no instalados (--no-root): ${missing[*]}"; return 0; }
        error "Faltan paquetes y se indicó --no-root: ${missing[*]}"
        return 1
    fi
    need_root || return 1
    _apt_update_once

    for spec in "${missing[@]}"; do
        found=""
        for alt in ${spec//|/ }; do pkg_available "$alt" && { found="$alt"; break; }; done
        if [[ -n "$found" ]]; then want+=("$found"); else unknown+=("$spec"); fi
    done

    if (( ${#want[@]} )); then
        # Simular antes: si APT quisiera quitar algo (p. ej. parte de XFCE), no seguir
        if ! removed=$(LC_ALL=C apt-get -s install --no-install-recommends "${want[@]}" 2>> "$LOG_FILE"); then
            error "APT no puede resolver: ${want[*]}"
            (( optional )); return
        fi
        removed=$(awk '/^Remv / {print $2}' <<< "$removed")
        for p in $removed; do
            if [[ " $APT_ALLOW_REMOVE " != *" $p "* ]]; then
                error "APT quitaría «$p» para instalar: ${want[*]}. No se instala"
                (( optional )); return
            fi
        done
        if run "Instalar ${want[*]}" sudo env DEBIAN_FRONTEND=noninteractive \
                apt-get install -y --no-install-recommends \
                -o Dpkg::Options::=--force-confold "${want[@]}"; then
            for p in "${want[@]}"; do record_pkg "$p"; done
        else
            (( optional )); return
        fi
    fi
    if (( ${#unknown[@]} )); then
        if (( optional )); then warn "No disponibles en tus repositorios (opcionales): ${unknown[*]}"
        else error "No disponibles en tus repositorios: ${unknown[*]}"; return 1; fi
    fi
    return 0
}

# git_fetch url commit nombre : descarga exactamente ese commit a la caché.
# La ruta queda en FETCHED_DIR.
FETCHED_DIR=""
git_fetch() {
    local url="$1" commit="$2" dir="$CACHE_DIR/src/$3"
    FETCHED_DIR="$dir"
    if is_dry; then sim "descargar $url (${commit:0:10})"; return 0; fi
    if [[ -d "$dir/.git" && "$(git -C "$dir" rev-parse HEAD 2>/dev/null)" == "$commit" ]]; then
        log "Ya descargado: $3"; return 0
    fi
    has git || { error "Falta git"; return 1; }
    rm -rf -- "$dir"
    mkdir -p -- "$dir"
    git -C "$dir" init -q || return 1
    run "Descargar $3" timeout 600 git -C "$dir" fetch --depth 1 "$url" "$commit" || return 1
    git -C "$dir" checkout -q --detach FETCH_HEAD || return 1
    [[ "$(git -C "$dir" rev-parse HEAD)" == "$commit" ]] || { error "El commit descargado no coincide"; return 1; }
}

# Compila con cargo como usuario normal, limitando los procesos según la RAM.
cargo_build() {
    local dir="$1" jobs mem; shift
    mem=$(awk '/MemAvailable/ {print int($2/1572864)}' /proc/meminfo)
    jobs=$(nproc)
    (( mem < 1 )) && mem=1
    (( jobs > mem )) && jobs=$mem
    info "La compilación puede tardar varios minutos ($jobs procesos)"
    run "Compilar $(basename "$dir")" env -C "$dir" cargo build --release --locked -j "$jobs" "$@"
}

remove_packages() {
    local file="$STATE_DIR/packages.tsv" comp pkg list=()
    [[ -s "$file" ]] || { info "Este proyecto no instaló paquetes"; return 0; }
    while IFS=$'\t' read -r -u 6 comp pkg; do
        is_installed "$comp" && continue
        pkg_installed "$pkg" && [[ " ${list[*]} " != *" $pkg "* ]] && list+=("$pkg")
    done 6< "$file"
    (( ${#list[@]} )) || { info "No hay paquetes que quitar (desinstala antes los componentes)"; return 0; }
    title "Paquetes instalados por este proyecto que ya no usa ningún componente"
    printf '  - %s\n' "${list[@]}"
    if is_dry; then sim "se quitarían esos paquetes"; return 0; fi
    need_root || return 1
    info "APT quitaría en total:"
    LC_ALL=C apt-get -s remove "${list[@]}" | awk '/^Remv / {print "  - " $2}'
    confirm "¿Quitar todos estos paquetes?" || { info "Cancelado"; return 0; }
    run "Quitar paquetes" sudo env DEBIAN_FRONTEND=noninteractive apt-get remove -y "${list[@]}"
}

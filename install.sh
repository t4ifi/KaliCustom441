#!/bin/bash
# ==============================================================================
# NexoraSys - Instalador modular para Kali Linux y Debian con XFCE4
# ==============================================================================
# Ayuda: ./install.sh --help      Prueba sin cambios: ./install.sh --dry-run
# ==============================================================================

set -uo pipefail
umask 022

ROOT_DIR="$(cd -- "$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")" && pwd)" || exit 1
NX_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/nexorasys"
NX_DATA="${XDG_DATA_HOME:-$HOME/.local/share}/nexorasys"

DRY_RUN=0 ASSUME_YES=0 NO_ROOT=0 FORCE=0 FORCE_SHORTCUTS=0 KEEP_PANELS=0
ACTION=install ONLY="" SKIP="" WITH_OPTIONAL=0 RESTORE_ID="" UNINSTALL="" INTERRUPTED=0

# --- Registro de componentes ----------------------------------------------------
COMPONENTS=()
declare -A COMP_MODE COMP_DESC
register() { COMPONENTS+=("$1"); COMP_MODE[$1]="$2"; COMP_DESC[$1]="$3"; }

for _f in "$ROOT_DIR"/lib/{common,system,state,xfconf,packages,migrate}.sh "$ROOT_DIR"/modules/*.sh; do
    # shellcheck source=/dev/null
    source "$_f" || { echo "No se pudo cargar $_f" >&2; exit 1; }
done
unset _f

usage() {
    cat <<EOF
NexoraSys - personalización de XFCE4 para Kali y Debian

Uso: ./install.sh [acción] [opciones]

Acciones (por defecto, instalar):
  --check                 Comprueba el sistema sin cambiar nada
  --list                  Lista los componentes y su estado
  --uninstall a,b|all     Desinstala componentes y recupera los originales
  --list-backups          Lista los backups
  --restore ID            Vuelve al estado anterior a esa ejecución
                          También: --restore latest | --restore original
  --remove-packages       Quita los paquetes que instaló este proyecto y ya no usa
  --recover-legacy        Recupera el XFCE que guardó el instalador antiguo

Opciones:
  --dry-run               Muestra lo que haría sin cambiar nada
  --only a,b              Instala solo esos componentes
  --skip a,b              Instala todo menos esos componentes
  --with-optional         Incluye también los componentes opcionales
  --keep-panels           Añade el panel del proyecto sin ocultar los tuyos
  --force                 Reinstala aunque hayas editado los archivos (con backup)
  --force-shortcuts       Sustituye atajos que ya estén en uso (con backup)
  --no-root               No usa sudo: omite paquetes y archivos del sistema
  -y, --yes               Responde que sí a las confirmaciones
  -h, --help              Muestra esta ayuda

Los logs y backups se guardan en: $STATE_DIR
EOF
}

parse_args() {
    local need_value
    while (( $# )); do
        need_value=0
        case "$1" in --only|--skip|--restore|--uninstall) need_value=1 ;; esac
        if (( need_value )) && [[ -z "${2:-}" || "$2" == -* ]]; then
            die "$1 necesita un valor. Consulta --help"
        fi
        case "$1" in
            --check)           ACTION=check ;;
            --list)            ACTION=list ;;
            --list-backups)    ACTION=list-backups ;;
            --restore)         ACTION=restore; RESTORE_ID="$2"; shift ;;
            --uninstall)       ACTION=uninstall; UNINSTALL="$2"; shift ;;
            --remove-packages) ACTION=remove-packages ;;
            --recover-legacy)  ACTION=recover-legacy ;;
            --dry-run)         DRY_RUN=1 ;;
            --only)            ONLY="$2"; shift ;;
            --skip)            SKIP="$2"; shift ;;
            --with-optional)   WITH_OPTIONAL=1 ;;
            --keep-panels)     KEEP_PANELS=1 ;;
            --force)           FORCE=1 ;;
            --force-shortcuts) FORCE_SHORTCUTS=1 ;;
            --no-root)         NO_ROOT=1 ;;
            -y|--yes)          ASSUME_YES=1 ;;
            -h|--help)         usage; exit 0 ;;
            *)                 die "Opción desconocida: $1. Consulta --help" ;;
        esac
        shift
    done
}

check_names() {
    local c
    for c in ${1//,/ }; do
        [[ -n "${COMP_MODE[$c]:-}" ]] || die "No existe el componente «$c». Consulta --list"
    done
}

select_components() {
    local c
    SELECTED=()
    check_names "$ONLY"; check_names "$SKIP"
    for c in "${COMPONENTS[@]}"; do
        if [[ -n "$ONLY" ]]; then
            [[ ",$ONLY," == *",$c,"* ]] || continue
        elif [[ "${COMP_MODE[$c]}" == optional && "$WITH_OPTIONAL" != 1 ]]; then
            continue
        fi
        [[ ",$SKIP," == *",$c,"* ]] && continue
        SELECTED+=("$c")
    done
}

cmd_list() {
    local c mark
    title "Componentes"
    for c in "${COMPONENTS[@]}"; do
        mark=" "; is_installed "$c" && mark="✓"
        printf '  [%s] %-15s %s%s\n' "$mark" "$c" "${COMP_DESC[$c]}" \
            "$([[ "${COMP_MODE[$c]}" == optional ]] && echo ' (opcional)')"
    done
}

# IMPORTANTE: llamar sin if, && ni ||. Bash desactiva «set -e» dentro de esos
# contextos y los errores de los módulos pasarían inadvertidos.
run_component() {
    local comp="$1" fn="mod_${1//-/_}" rc
    title "$comp: ${COMP_DESC[$comp]}"
    CUR_COMP="$comp"
    is_dry || echo "$comp" > "$RUN_DIR/current"
    (
        set -eE
        trap 'log "Fallo en la línea $LINENO de ${BASH_SOURCE[0]##*/}: $BASH_COMMAND"' ERR
        "${fn}_install"
        if ! is_dry && declare -F "${fn}_verify" >/dev/null; then "${fn}_verify"; fi
    )
    rc=$?
    if (( INTERRUPTED )) || (( rc != 0 )); then
        if ! is_dry; then
            warn "$comp no se completó: deshago sus cambios"
            rollback_component "$RUN_DIR" "$comp"
        fi
        (( rc )) || rc=130
    elif ! is_dry; then
        touch "$LEDGER_DIR/$comp.tsv"
        ok "$comp listo"
    fi
    is_dry || rm -f "$RUN_DIR/current"
    CUR_COMP="main"
    return "$rc"
}

cmd_install() {
    local c done_list=() failed=()
    preflight || die "Corrige los errores anteriores. No se ha modificado nada"
    select_components
    (( ${#SELECTED[@]} )) || die "No hay componentes que instalar"

    title "Plan"
    for c in "${SELECTED[@]}"; do printf '  - %-15s %s\n' "$c" "${COMP_DESC[$c]}"; done
    if is_dry; then info "Simulación: no se modificará nada"; migrate_old_name
    else
        info "Todo cambio se guarda antes en $BACKUP_DIR"
        confirm "¿Continuar?" || { info "Cancelado. No se ha modificado nada"; return 0; }
        recover_interrupted || die "No se pudo recuperar la ejecución interrumpida"
        migrate_old_name || die "No se ha instalado nada más"
        run_begin
    fi

    trap 'INTERRUPTED=1' INT TERM HUP
    for c in "${SELECTED[@]}"; do
        run_component "$c"
        if (( $? == 0 )); then done_list+=("$c"); else failed+=("$c"); fi
        (( INTERRUPTED )) && { warn "Instalación interrumpida"; break; }
    done
    trap - INT TERM HUP

    local run_id="${RUN_DIR##*/}"
    health_check || true
    run_end

    title "Resumen"
    (( ${#done_list[@]} )) && ok "Completados: ${done_list[*]}"
    if (( ${#failed[@]} )); then 
        error "Con errores (deshechos): ${failed[*]}"
        info "Para reintentar solo eso: ./install.sh --only $(IFS=,; echo "${failed[*]}")"
    fi
    if is_dry; then info "Simulación terminada. Log: $LOG_FILE"
    else
        if [[ -n "$RUN_DIR" ]]; then info "Deshacer esta instalación: ./install.sh --restore $run_id"
        else info "No hacía falta ningún cambio"; fi
        info "Cierra sesión y vuelve a entrar para aplicar fuentes, shell y cursor"
        info "Log: $LOG_FILE"
    fi
    (( ${#failed[@]} == 0 && INTERRUPTED == 0 ))
}

cmd_uninstall() {
    local c i list=() rc=0
    if [[ "$UNINSTALL" == all ]]; then
        for c in "${COMPONENTS[@]}"; do is_installed "$c" && list+=("$c"); done
    else
        check_names "$UNINSTALL"
        for c in "${COMPONENTS[@]}"; do [[ ",$UNINSTALL," == *",$c,"* ]] && list+=("$c"); done
    fi
    (( ${#list[@]} )) || { info "No hay componentes instalados"; return 0; }
    title "Se desinstalará"
    printf '  - %s\n' "${list[@]}"
    is_dry || confirm "¿Continuar?" || { info "Cancelado"; return 0; }
    recover_interrupted || return 1
    # Al revés que la instalación
    for (( i=${#list[@]}-1; i>=0; i-- )); do
        uninstall_component "${list[i]}" || rc=1
    done
    health_check || true
    info "Los paquetes APT siguen instalados. Para quitarlos: ./install.sh --remove-packages"
    return "$rc"
}

cmd_restore() {
    recover_interrupted || return 1
    restore_to "$RESTORE_ID" || return 1
    health_check || true
}

# El instalador antiguo movía ~/.config/xfce4 y ~/.profile a «*-00». Solo se
# puede devolver sin sesión gráfica: xfconfd sobrescribiría los archivos.
cmd_recover_legacy() {
    local x="$HOME/.config/xfce4" p="$HOME/.profile" stamp
    [[ -d "$x-00" || -f "$p-00" ]] || { info "No hay copias del instalador antiguo"; return 0; }
    title "Recuperar la configuración anterior al instalador antiguo"
    [[ -d "$x-00" ]] && echo "  - ~/.config/xfce4-00 -> ~/.config/xfce4"
    [[ -f "$p-00" ]] && echo "  - ~/.profile-00 -> ~/.profile"
    info "Lo actual no se borra: se renombra con la fecha"
    if is_dry; then sim "se harían los cambios anteriores"; return 0; fi
    if pgrep -u "$UID" -x xfce4-session >/dev/null; then
        error "Cierra la sesión gráfica, entra en una consola (Ctrl+Alt+F3) y repite el comando"
        return 1
    fi
    if [[ -d "$LEDGER_DIR" && -n "$(ls -A "$LEDGER_DIR")" ]]; then
        error "Hay componentes del instalador nuevo. Ejecuta antes: ./install.sh --uninstall all"
        return 1
    fi
    confirm "¿Continuar?" || { info "Cancelado"; return 0; }
    stamp=$(date +%Y%m%d-%H%M%S)
    if [[ -d "$x-00" ]]; then
        if pgrep -u "$UID" -x xfconfd >/dev/null; then
            # Sin sesión gráfica nadie lo usa; D-Bus lo vuelve a iniciar si hace falta
            pkill -u "$UID" -x xfconfd; sleep 1
        fi
        if [[ -e "$x" ]]; then mv -T -- "$x" "$x.nexora-$stamp" || return 1; fi
        mv -T -- "$x-00" "$x" || return 1
    fi
    if [[ -f "$p-00" ]]; then
        if [[ -e "$p" ]]; then mv -T -- "$p" "$p.nexora-$stamp" || return 1; fi
        mv -T -- "$p-00" "$p" || return 1
    fi
    ok "Recuperado. Vuelve a iniciar la sesión gráfica"
}

main() {
    parse_args "$@"
    (( EUID != 0 )) || die "No ejecutes esto como root ni con sudo. Se pedirá la contraseña cuando haga falta"
    [[ -n "${HOME:-}" && -d "$HOME" ]] || die "HOME no es válido"
    adopt_session_env

    case "$ACTION" in
        check)        preflight; exit ;;
        list)         cmd_list; exit ;;
        list-backups) list_backups; exit ;;
    esac

    if is_dry; then
        LOG_FILE=$(mktemp "${TMPDIR:-/tmp}/nexora-dryrun-XXXXXX.log") || die "No se pudo crear el log"
    else
        state_init || die "No se pudo crear $STATE_DIR"
        state_lock
        LOG_FILE="$STATE_DIR/logs/$(date +%Y%m%d-%H%M%S)-$ACTION.log"
    fi
    log "NexoraSys $ACTION | args: $* | commit: $(git -C "$ROOT_DIR" rev-parse --short HEAD 2>/dev/null)"
    log "$(os_field PRETTY_NAME) | panel $(pkg_version xfce4-panel) | xfwm4 $(pkg_version xfwm4) | kernel $(uname -r)"

    case "$ACTION" in
        install)         cmd_install ;;
        uninstall)       cmd_uninstall ;;
        restore)         cmd_restore ;;
        remove-packages) remove_packages ;;
        recover-legacy)  cmd_recover_legacy ;;
    esac
    exit $?
}

main "$@"

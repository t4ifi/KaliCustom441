# shellcheck shell=bash
# ==============================================================================
# lib/system.sh - Detección del sistema, de la sesión XFCE y comprobaciones
# ==============================================================================

os_field() {
    # Subshell: no contamina el entorno con las variables de os-release
    ( . /etc/os-release 2>/dev/null && eval "printf '%s' \"\${$1:-}\"" )
}

# --- Distribución ---------------------------------------------------------------
# El mismo instalador sirve para Kali y Debian. Todo lo que cambia entre las dos
# pasa por estas funciones o por comprobar si un paquete existe.

is_kali() { [[ "$(os_field ID)" == kali ]]; }

# ok | antiguo | sin-probar
distro_support() {
    local id ver; id=$(os_field ID); ver=$(os_field VERSION_ID)
    case "$id" in
        kali) echo ok ;;
        debian) if [[ -z "$ver" ]] || (( ${ver%%.*} > 13 )); then echo sin-probar
                elif (( ${ver%%.*} == 13 )); then echo ok
                else echo antiguo; fi ;;
        *) echo sin-probar ;;
    esac
}

# Terminal principal de cada sistema: se conserva junto a kitty
main_terminal() { if is_kali; then echo qterminal; else echo xfce4-terminal; fi; }

main_terminal_desktop() {
    local f
    for f in "$(main_terminal)" xfce4-terminal-emulator; do
        [[ -f "/usr/share/applications/$f.desktop" ]] && { echo "$f.desktop"; return 0; }
    done
    echo "$(main_terminal).desktop"
}

# Kali trae una plantilla de .zshrc; Debian no, y se parte de un archivo vacío
skel_zshrc() { if [[ -f /etc/skel/.zshrc ]]; then echo /etc/skel/.zshrc; else echo /dev/null; fi; }

pkg_version() { dpkg-query -W -f='${Version}' "$1" 2>/dev/null || true; }

is_vm() { has systemd-detect-virt && systemd-detect-virt --vm --quiet; }

# Si se ejecuta desde una TTY mientras hay una sesión XFCE abierta, usa el
# DISPLAY y el bus de esa sesión. Solo lee procesos del propio usuario.
adopt_session_env() {
    local pid var value
    if [[ -z "${DBUS_SESSION_BUS_ADDRESS:-}" && -S "/run/user/$UID/bus" ]]; then
        export DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$UID/bus"
    fi
    [[ -n "${DISPLAY:-}" ]] && return 0
    pid=$(pgrep -u "$UID" -x xfce4-session | head -n 1) || true
    [[ -n "$pid" && -r "/proc/$pid/environ" ]] || return 0
    while IFS='=' read -r -d '' var value; do
        case "$var" in
            DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS) export "$var=$value" ;;
        esac
    done < "/proc/$pid/environ"
}

in_xfce_session() { [[ -n "${DISPLAY:-}" ]] && pgrep -u "$UID" -x xfce4-session >/dev/null 2>&1; }

have_xfconf() { has xfconf-query && has gdbus && xfconf-query -l >/dev/null 2>&1; }

free_mb() { df -Pm "$1" 2>/dev/null | awk 'NR==2 {print $4}'; }

# Comprobaciones previas. No modifica nada. Devuelve 1 si hay errores.
preflight() {
    local errors=0 name ver mb
    title "Comprobación del sistema"

    if (( EUID == 0 )); then
        error "No ejecutes el instalador como root ni con sudo: dejaría archivos de root en tu HOME"
        return 1
    fi
    ok "Usuario: $(id -un)"

    name=$(os_field PRETTY_NAME); ver=$(os_field VERSION_ID)
    case "$(distro_support)" in
        ok) ok "Sistema: ${name:-desconocido} (${ver:-versión desconocida})" ;;
        antiguo) error "$name es demasiado antiguo: se necesita Debian 13 o posterior"; errors=$((errors + 1)) ;;
        *) warn "${name:-Sistema desconocido}: no está probado. Los sistemas previstos son Kali y Debian 13" ;;
    esac
    # Debian no configura sudo si al instalarlo se eligió una contraseña de root
    if [[ "${NO_ROOT:-0}" != 1 ]]; then
        if ! has sudo; then
            error "Falta sudo. Como root: apt install sudo && usermod -aG sudo $(id -un); después reinicia la sesión"
            errors=$((errors + 1))
        elif ! id -nG | grep -qwE 'sudo|wheel|kali-trusted'; then
            warn "Tu usuario no está en el grupo sudo. Si falla: como root, usermod -aG sudo $(id -un) y reinicia la sesión"
        fi
    fi

    if has xfce4-panel && has xfwm4; then
        ver=$(pkg_version xfce4-panel)
        ok "XFCE: panel ${ver:-?}, xfwm4 $(pkg_version xfwm4)"
        if [[ -n "$ver" ]] && dpkg --compare-versions "$ver" lt 4.16; then
            error "Se necesita XFCE 4.16 o posterior"
            errors=$((errors + 1))
        fi
    else
        error "XFCE4 no está instalado"
        errors=$((errors + 1))
    fi

    if in_xfce_session; then
        ok "Sesión XFCE activa (DISPLAY=$DISPLAY)"
    else
        warn "No hay una sesión XFCE activa: los componentes de escritorio no se podrán aplicar"
    fi
    if have_xfconf; then
        ok "xfconf responde"
    else
        warn "xfconf no responde: no se podrán aplicar ajustes de XFCE"
        has gdbus || warn "Falta gdbus: sudo apt install libglib2.0-bin"
        has xfconf-query || warn "Falta xfconf-query: sudo apt install xfconf"
    fi
    if is_vm; then
        info "Máquina virtual ($(systemd-detect-virt 2>/dev/null)): Picom usará xrender"
    fi

    mb=$(free_mb "$HOME")
    if [[ -n "$mb" ]] && (( mb < 3000 )); then
        error "Espacio libre insuficiente en HOME: ${mb} MB (se necesitan 3000)"
        errors=$((errors + 1))
    else
        ok "Espacio libre en HOME: ${mb:-?} MB"
    fi

    for name in python3 git dpkg-query apt-get; do
        has "$name" || { error "Falta el comando $name"; errors=$((errors + 1)); }
    done

    for name in Components Config scripts templates; do
        [[ -d "$ROOT_DIR/$name" ]] || { error "Falta la carpeta $name del repositorio"; errors=$((errors + 1)); }
    done
    if grep -q $'\r' "$ROOT_DIR/templates/bin/nexora-picom" 2>/dev/null; then
        error "Los archivos tienen finales de línea de Windows (CRLF). Clona el repositorio con git dentro de Linux"
        errors=$((errors + 1))
    fi

    legacy_report
    (( errors == 0 ))
}

# Rastros del instalador antiguo. Solo informa; lo repara el módulo «legacy».
legacy_report() {
    local found=0
    [[ -d "$HOME/.config/xfce4-00" ]] && { found=1; warn "Instalación antigua: existe ~/.config/xfce4-00 (tu XFCE original)"; }
    [[ -f "$HOME/.profile-00" ]]      && { found=1; warn "Instalación antigua: existe ~/.profile-00 (tu .profile original)"; }
    [[ -x /usr/local/bin/picom ]]     && { found=1; warn "Instalación antigua: /usr/local/bin/picom compilado a mano (se usará /usr/bin/picom)"; }
    [[ -d /opt/kitty ]]               && { found=1; warn "Instalación antigua: /opt/kitty duplica el paquete kitty"; }
    if (( found )); then
        info "Para recuperar el escritorio anterior consulta --recover-legacy en el README"
    fi
    return 0
}

# Tras instalar o restaurar: el escritorio debe seguir en pie.
# Solo arranca lo que falte; no mata nada.
health_check() {
    is_dry && return 0
    in_xfce_session || return 0
    title "Estado del escritorio"
    if ! pgrep -u "$UID" -x xfwm4 >/dev/null; then
        warn "xfwm4 no está activo; lo inicio"
        setsid -f xfwm4 --replace >/dev/null 2>&1 < /dev/null 9>&- || true
        sleep 2
    fi
    pgrep -u "$UID" -x xfce4-panel >/dev/null || panel_start || true
    local proc rc=0
    for proc in xfwm4 xfce4-panel xfsettingsd xfdesktop; do
        if pgrep -u "$UID" -x "$proc" >/dev/null; then ok "$proc activo"
        else warn "$proc no está activo"; rc=1; fi
    done
    return "$rc"
}

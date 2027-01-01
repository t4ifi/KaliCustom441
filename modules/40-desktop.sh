# shellcheck shell=bash
# Gestor de ventanas, compositor, bloqueo, barra lateral, panel y atajos

register xfwm4 default "Ventanas Everblush, márgenes, nombres de escritorios y sin pitido"
mod_xfwm4_install() {
    local g=/general
    need_xfconf
    install_tree "$ROOT_DIR/Components/GTK-XFWM-Everblush-Theme/Everblush-xfwm" "$HOME/.themes/Everblush-xfwm"
    # Solo aspecto. No se tocan foco, desplazamiento ni comportamiento de ventanas.
    xf_set xfwm4 $g/theme string Everblush-xfwm
    xf_set xfwm4 $g/button_layout string "|"
    xf_set xfwm4 $g/title_font string "Roboto 0"
    xf_set xfwm4 $g/title_alignment string left
    xf_set xfwm4 $g/placement_mode string center
    xf_set xfwm4 $g/cycle_tabwin_mode int 1
    xf_set xfwm4 $g/margin_top int 12
    xf_set xfwm4 $g/margin_bottom int 12
    xf_set xfwm4 $g/margin_right int 12
    xf_set xfwm4 $g/margin_left int 72
    xf_set xsettings /Gtk/DecorationLayout string ":"
    short_workspace_names
    # XFCE hace sonar el altavoz interno al cerrar sesión. Kali ya lo apaga.
    if [[ ! -f /etc/xdg/autostart/xfce-disable-motherboard-beep.desktop ]]; then
        install_file "$ROOT_DIR/templates/autostart/kc441-sin-pitido.desktop" "$HOME/.config/autostart/kc441-sin-pitido.desktop"
        if ! is_dry && in_xfce_session; then xset b off >> "$LOG_FILE" 2>&1 || true; fi
    fi
}

# «Área de trabajo 1» no cabe en el panel. Como en Kali, pasan a ser números,
# pero solo si son los nombres de fábrica: los que haya puesto el usuario se respetan.
short_workspace_names() {
    local cur name
    cur=$(xf_get xfwm4 /general/workspace_names) || cur=""
    while IFS= read -r name; do
        [[ -z "$name" || "$name" =~ ^.+\ [0-9]+$ ]] || return 0
    done <<< "$cur"
    xf_set_array xfwm4 /general/workspace_names string 1 2 3 4 5 6 7 8 9 10
}

register desktop-icons default "Ocultar los iconos del escritorio"
mod_desktop_icons_install() {
    need_xfconf
    xf_set xfce4-desktop /desktop-icons/style int 0     # 0: ninguno, 2: archivos y accesos
}

register picom default "Compositor Picom (con vuelta automática al de XFCE si falla)"
mod_picom_install() {
    apt_ensure picom
    need_xfconf
    install_file "$ROOT_DIR/Components/picom-config/picom.conf" "$HOME/.config/picom/picom.conf"
    install_file "$ROOT_DIR/templates/bin/kc441-picom" "$HOME/.local/bin/kc441-picom" 755
    render_file "$ROOT_DIR/templates/autostart/kc441-picom.desktop" "$HOME/.config/autostart/kc441-picom.desktop"
    # Dos compositores a la vez corrompen la pantalla: se apaga el de xfwm4
    xf_set xfwm4 /general/use_compositing bool false
    if is_dry; then return 0; fi
    if in_xfce_session; then
        "$HOME/.local/bin/kc441-picom" restart 9>&- >> "$LOG_FILE" 2>&1 ||
            warn "Picom no arrancó; queda activo el compositor de XFCE"
    fi
}
mod_picom_before_undo() {
    [[ -x "$HOME/.local/bin/kc441-picom" ]] && "$HOME/.local/bin/kc441-picom" stop >/dev/null 2>&1
    return 0
}

register lock default "Bloqueo de pantalla i3lock-color Everblush"
mod_lock_install() {
    local own="$HOME/.local/bin/i3lock-color" locker=i3lock
    if is_kali || pkg_installed i3lock-color || pkg_available i3lock-color; then
        # Sustituye a i3lock: es el único paquete que se permite quitar
        APT_ALLOW_REMOVE="i3lock" apt_ensure i3lock-color
    else
        # Debian no lo empaqueta: se compila solo para este usuario. El i3lock de
        # Debian se queda: aporta /etc/pam.d/i3lock y sirve de respaldo.
        apt_ensure i3lock
        locker="$own"
        if [[ ! -x "$own" ]]; then build_i3lock_color "$own"; fi
    fi
    install_file "$ROOT_DIR/Components/i3lock-color-everblush/i3lock-everblush" "$HOME/.local/bin/i3lock-everblush" 755
    need_xfconf
    # Sin comprobarlo, un i3lock normal dejaría el equipo sin bloqueo
    if ! is_dry && { ! grep -q "insidever-color" "$(command -v "$locker" || echo /dev/null)" ||
                     ! "$locker" --version >/dev/null 2>&1; }; then
        error "No hay un i3lock-color que funcione; no se cambia el bloqueo"
        return 1
    fi
    xf_set xfce4-session /general/LockCommand string "$HOME/.local/bin/i3lock-everblush"
}

I3LOCK_URL=https://github.com/Raymo111/i3lock-color.git
I3LOCK_COMMIT=7b2badbb407ef5fce1eb338a98974ad5f70e226e     # 2.13.c.5
build_i3lock_color() {
    local src="$CACHE_DIR/i3lock-color-build"
    apt_ensure autoconf automake gcc make pkg-config libpam0g-dev libcairo2-dev libfontconfig1-dev \
        libxcb-composite0-dev libev-dev libx11-xcb-dev libxcb-xkb-dev libxcb-xinerama0-dev libxcb-randr0-dev \
        libxcb-image0-dev libxcb-util0-dev libxcb-xrm-dev libxkbcommon-dev libxkbcommon-x11-dev \
        libjpeg-dev libgif-dev
    git_fetch "$I3LOCK_URL" "$I3LOCK_COMMIT" i3lock-color
    if is_dry; then sim "compilar i3lock-color e instalarlo en $1"; return 0; fi
    # Sin la carpeta .git toma la versión de su archivo I3LOCK_VERSION
    rm -rf -- "$src"; mkdir -p -- "$src/build"
    git -C "$FETCHED_DIR" archive HEAD | tar -xf - -C "$src"
    run "Preparar i3lock-color" env -C "$src" autoreconf -fi
    run "Configurar i3lock-color" env -C "$src/build" ../configure --prefix=/usr --sysconfdir=/etc
    run "Compilar i3lock-color" make -C "$src/build"
    install_file "$src/build/i3lock" "$1" 755
    rm -rf -- "$src"
}

register eww default "Barra lateral EWW (se compila; tarda varios minutos)"
EWW_URL=https://github.com/elkowar/eww.git
EWW_COMMIT=48f5aa8b379adf29da0b0bb9ca04164f65d8bdaa
mod_eww_install() {
    local bin="$HOME/.local/bin/eww"
    apt_ensure jq curl brightnessctl pulseaudio-utils
    if [[ -x "$bin" ]] || has eww; then
        log "EWW ya está instalado"
    else
        apt_ensure build-essential pkg-config cargo libgtk-3-dev libdbusmenu-gtk3-dev
        git_fetch "$EWW_URL" "$EWW_COMMIT" eww
        cargo_build "$FETCHED_DIR" --no-default-features --features x11
        if is_dry; then sim "instalar eww en $bin"
        else install_file "$FETCHED_DIR/target/release/eww" "$bin" 755; fi
    fi
    install_tree "$ROOT_DIR/Components/eww" "$HOME/.config/eww"
    if ! is_dry; then find "$HOME/.config/eww/scripts" -type f -exec chmod 755 {} +; fi
    install_file "$ROOT_DIR/templates/bin/kc441-sidebar" "$HOME/.local/bin/kc441-sidebar" 755
    # Ajustes personales (clave y ciudad): solo se crean si no existen
    [[ -e "$KC_CONFIG/weather.conf" ]] || install_file "$ROOT_DIR/templates/weather.conf" "$KC_CONFIG/weather.conf" 600
}
mod_eww_verify() { [[ -x "$HOME/.local/bin/eww" ]] || has eww; }
mod_eww_before_undo() {
    local bin; bin=$(command -v eww || echo "$HOME/.local/bin/eww")
    [[ -x "$bin" ]] && pgrep -u "$UID" -x eww >/dev/null && "$bin" kill >/dev/null 2>&1
    return 0
}

# --- Panel --------------------------------------------------------------------
# Se crea un panel nuevo con identificadores propios (panel 441, plugins 44101 a
# 44117). Los paneles y plugins del usuario quedan guardados sin modificar, y
# desinstalar consiste en volver a activarlos.
register panel default "Panel lateral XFCE con Docklike, Whisker Menu y monitores"
PANEL_ID=441
mod_panel_install() {
    local c=xfce4-panel P="/panels/panel-$PANEL_ID" d="$HOME/.config/xfce4/panel"
    local geo x=36 y=540 w h ox oy ids=() old=() id wm="/plugins/plugin-44108" web=firefox-esr.desktop
    need_xfconf
    if ! is_dry && ! in_xfce_session; then
        error "El panel solo puede instalarse desde una sesión XFCE"; return 1
    fi
    apt_ensure xfce4-docklike-plugin xfce4-whiskermenu-plugin xfce4-genmon-plugin
    apt_ensure --optional xfce4-pulseaudio-plugin xfce4-power-manager-plugins x11-xserver-utils

    install_tree "$ROOT_DIR/Components/home-config/.assets" "$KC_DATA/assets"
    install_tree "$ROOT_DIR/Components/xfce4-panel/genmon" "$KC_DATA/genmon"
    if ! is_dry; then find "$KC_DATA/genmon" -type f -exec chmod 755 {} +; fi
    # Los medidores dibujan sus iconos con esta fuente
    if [[ "$(fc-list : family 2>/dev/null)" != *feather* ]]; then
        install_file "$ROOT_DIR/Components/fonts/feather.ttf" "$HOME/.local/share/fonts/KaliCustom441-panel/feather.ttf"
        run "Actualizar la caché de fuentes" fc-cache -f "$HOME/.local/share/fonts"
    fi

    if is_installed panel && [[ "${FORCE:-0}" != 1 ]] && grep -qx "$PANEL_ID" <<< "$(xf_get $c /panels)"; then
        info "El panel ya está instalado; conservo tus ajustes (--force lo reaplica)"; return 0
    fi

    if ! is_dry; then panel_stop; fi      # desde aquí, cualquier fallo lo vuelve a abrir

    install_file "$ROOT_DIR/Components/xfce4-panel/docklike.rc" "$d/docklike-44103.rc"
    render_file "$ROOT_DIR/Components/xfce4-panel/logout.desktop" \
        "$d/launcher-44101/kc441-logout.desktop"

    # Posición según el monitor principal real (el original era fijo para 1080p)
    geo=$(xrandr --query 2>/dev/null | awk '
        $2=="connected" && match($0, /[0-9]+x[0-9]+\+[0-9]+\+[0-9]+/) {
            g=substr($0, RSTART, RLENGTH); if (!first) first=g; if ($3=="primary") prim=g }
        END {print prim ? prim : first}') || geo=""
    if [[ "$geo" =~ ^([0-9]+)x([0-9]+)\+([0-9]+)\+([0-9]+)$ ]]; then
        w=${BASH_REMATCH[1]} h=${BASH_REMATCH[2]} ox=${BASH_REMATCH[3]} oy=${BASH_REMATCH[4]}
        x=$((ox + 36)); y=$((oy + h / 2))
        log "Monitor principal ${w}x${h}+${ox}+${oy}"
    fi

    # Plugins: solo los que existen de verdad. Uno ausente muestra un error en el panel.
    panel_plugin 44108 whiskermenu
    panel_plugin 44104 pager
    if plugin_exists docklike; then panel_plugin 44103 docklike; else panel_plugin 44103 tasklist; fi
    panel_plugin 44107 separator
    panel_plugin 44106 systray
    panel_plugin 44112 separator
    panel_plugin 44115 genmon
    panel_plugin 44117 genmon
    panel_plugin 44116 genmon
    panel_plugin 44102 separator
    panel_plugin 44109 pulseaudio
    panel_plugin 44110 power-manager-plugin
    panel_plugin 44101 launcher

    xf_set $c /plugins/plugin-44104/rows uint 4
    xf_set $c /plugins/plugin-44104/miniature-view bool false
    xf_set $c /plugins/plugin-44104/workspace-scrolling bool false
    xf_set $c /plugins/plugin-44107/expand bool true
    xf_set $c /plugins/plugin-44107/style uint 0
    xf_set $c /plugins/plugin-44112/expand bool false
    xf_set $c /plugins/plugin-44106/square-icons bool true
    xf_set $c /plugins/plugin-44106/single-row bool true
    xf_set $c /plugins/plugin-44106/symbolic-icons bool true
    xf_set $c /plugins/plugin-44106/show-frame bool false
    xf_set $c /plugins/plugin-44109/enable-keyboard-shortcuts bool true
    xf_set_array $c /plugins/plugin-44101/items string kc441-logout.desktop

    # genmon y Whisker Menu actuales guardan sus ajustes en xfconf, no en .rc
    genmon_plugin 44115 cpu.sh 2000
    genmon_plugin 44116 datetime.sh 1000
    genmon_plugin 44117 mem.sh 2000

    xf_set $c $wm/button-icon string "$KC_DATA/assets/icons/shield.svg"
    xf_set $c $wm/show-button-title bool false
    xf_set $c $wm/show-button-icon bool true
    xf_set $c $wm/launcher-show-description bool false
    xf_set $c $wm/launcher-show-tooltip bool false
    xf_set $c $wm/launcher-icon-size int 1
    xf_set $c $wm/category-icon-size int -1
    xf_set $c $wm/view-mode int 1
    xf_set $c $wm/recent-items-max int 0
    xf_set $c $wm/position-commands-alternate bool true
    xf_set $c $wm/profile-shape int 2
    xf_set $c $wm/menu-width int 422
    xf_set $c $wm/menu-height int 588
    xf_set $c $wm/menu-opacity int 90
    # El bloqueo pasa por xflock4: usa i3lock si está y, si no, el de XFCE
    xf_set $c $wm/command-lockscreen string xflock4
    xf_set $c $wm/show-command-lockscreen bool true
    xf_set $c $wm/show-command-settings bool false
    xf_set $c $wm/show-command-profile bool false
    xf_set $c $wm/show-command-menueditor bool false
    if [[ -f /usr/share/applications/librewolf.desktop ]]; then web=librewolf.desktop; fi
    xf_set_array $c $wm/favorites string thunar.desktop "$web" kitty.desktop \
        "$(main_terminal_desktop)" xfce4-taskmanager.desktop

    xf_set $c "$P/position" string "p=0;x=$x;y=$y"
    xf_set $c "$P/position-locked" bool true
    xf_set $c "$P/mode" uint 2
    xf_set $c "$P/size" uint 45
    xf_set $c "$P/icon-size" uint 16
    xf_set $c "$P/length" uint 98
    xf_set $c "$P/length-adjust" bool false
    xf_set $c "$P/autohide-behavior" uint 0
    xf_set $c "$P/background-style" uint 1
    xf_set_array $c "$P/background-rgba" double 0.094118 0.121569 0.129412 1
    xf_set_array $c "$P/plugin-ids" int "${ids[@]}"

    # Último paso: activar el panel. Hasta aquí no ha cambiado nada visible.
    if [[ "${KEEP_PANELS:-0}" == 1 ]]; then
        while IFS= read -r id; do [[ "$id" =~ ^[0-9]+$ && "$id" != "$PANEL_ID" ]] && old+=("$id"); done \
            <<< "$(xf_get $c /panels)"
    fi
    xf_set_array $c /panels int "${old[@]}" "$PANEL_ID"
    if is_dry; then return 0; fi
    panel_start
}

# menu_favorite viejo nuevo : cambia un favorito del menú sin tocar los demás
menu_favorite() {
    local prop=/plugins/plugin-44108/favorites cur f list=()
    have_xfconf || return 0
    cur=$(xf_get xfce4-panel "$prop") || return 0
    grep -qxF -- "$1" <<< "$cur" || return 0
    while IFS= read -r f; do
        if [[ "$f" == "$1" ]]; then f="$2"; fi
        if [[ -n "$f" && " ${list[*]} " != *" $f "* ]]; then list+=("$f"); fi
    done <<< "$cur"
    xf_set_array xfce4-panel "$prop" string "${list[@]}"
}

plugin_exists() {
    local base
    case "$1" in
        pager|separator|systray|launcher|tasklist) return 0 ;;   # internos del panel
    esac
    for base in /usr/share /usr/local/share; do
        [[ -f "$base/xfce4/panel/plugins/$1.desktop" ]] && return 0
    done
    return 1
}
# Usa «ids» de mod_panel_install (bash tiene ámbito dinámico)
panel_plugin() {
    if ! plugin_exists "$2" && ! is_dry; then warn "Plugin $2 no disponible; se omite"; return 0; fi
    xf_set xfce4-panel "/plugins/plugin-$1" string "$2"
    ids+=("$1")
}
genmon_plugin() {
    local b="/plugins/plugin-$1" ver tmp
    xf_set xfce4-panel "$b/command" string "$KC_DATA/genmon/$2"
    xf_set xfce4-panel "$b/use-label" bool false
    xf_set xfce4-panel "$b/update-period" int "$3"
    xf_set xfce4-panel "$b/enable-single-row" bool true
    xf_set xfce4-panel "$b/font" string "Roboto 10"
    # Las versiones anteriores a la 4.2 (Debian 13) solo leen un archivo .rc
    ver=$(pkg_version xfce4-genmon-plugin)
    if [[ -n "$ver" ]] && dpkg --compare-versions "$ver" lt 4.2; then
        tmp=$(mktemp)
        printf 'Command=%s\nUseLabel=0\nText=\nUpdatePeriod=%s\nFont=Roboto 10\n' "$KC_DATA/genmon/$2" "$3" > "$tmp"
        install_file "$tmp" "$HOME/.config/xfce4/panel/genmon-$1.rc"
        rm -f "$tmp"
    fi
}

mod_panel_verify() {
    pgrep -u "$UID" -x xfce4-panel >/dev/null || { error "El panel no está activo"; return 1; }
    grep -qx "$PANEL_ID" <<< "$(xf_get xfce4-panel /panels)" || { error "El panel no quedó activado"; return 1; }
}
mod_panel_before_undo() { have_xfconf && panel_stop; return 0; }
mod_panel_after_undo()  { panel_start; }

# --- Atajos -------------------------------------------------------------------
register shortcuts default "Atajos de teclado y su editor gráfico (Win+Espacio)"
mod_shortcuts_install() {
    local b="$HOME/.local/bin" n ch=xfce4-keyboard-shortcuts created=0 rofi="rofi -show drun -theme nord"
    need_xfconf
    apt_ensure python3-gi gir1.2-gtk-3.0
    install_file "$ROOT_DIR/scripts/kc441-atajos" "$b/kc441-atajos" 755
    render_file "$ROOT_DIR/templates/applications/kc441-atajos.desktop" "$HOME/.local/share/applications/kc441-atajos.desktop"
    # Sin «override», XFCE ignora la rama custom y la recrea al iniciar sesión
    if ! is_dry && [[ "$(xf_get $ch /commands/custom/override)" != true ]]; then
        warn "XFCE aún no ha creado tus atajos; cierra y abre sesión y repite: --only shortcuts"
        return 0
    fi
    # ¿Ya se crearon en otra ejecución? Entonces mandan los cambios del usuario
    if grep -qs $'\txfconf\t' "$LEDGER_DIR/shortcuts.tsv" && [[ "${FORCE:-0}" != 1 ]]; then created=1; fi

    # Hasta la versión 3.1, Win+Espacio abría Rofi
    if [[ "$(xf_get $ch '/commands/custom/<Super>space')" == "$rofi" ]]; then
        xf_reset $ch '/commands/custom/<Super>space'
    fi
    if (( ! created )) || ! command_bound "$b/kc441-atajos"; then bind_key commands "<Super>space" "$b/kc441-atajos"; fi
    if (( ! created )) || ! command_bound "$rofi"; then bind_key commands "<Super>a" "$rofi"; fi
    if (( created )); then info "Conservo tus atajos (--force vuelve a crear los del proyecto)"; return 0; fi

    bind_key commands "<Super>Return" kitty
    bind_key commands "<Super>s" "$b/kc441-sidebar"
    bind_key commands "<Super>c" "$b/kc441-picom toggle"
    bind_key commands "<Super>l" xflock4
    bind_key commands "<Primary><Alt>p" "xfce4-display-settings --minimal"
    bind_key commands "<Primary><Alt>x" xkill
    bind_key commands "<Primary><Alt>m" xfce4-taskmanager
    bind_key commands "<Primary><Alt>s" xfce4-screenshooter
    bind_key xfwm4 "<Super>q" close_window_key
    for n in 1 2 3 4 5 6 7 8 9; do bind_key xfwm4 "<Super>$n" "workspace_${n}_key"; done
}

mod_shortcuts_verify() { python3 -c 'import gi; gi.require_version("Gtk", "3.0"); from gi.repository import Gtk'; }

# ¿Algún atajo ejecuta ya esta orden?
command_bound() {
    LC_ALL=C.UTF-8 xfconf-query -c xfce4-keyboard-shortcuts -lv 2>/dev/null |
        awk -v want="$1" '$1 ~ "^/commands/custom/" {sub(/^[^ ]+ +/, ""); sub(/ +$/, ""); if ($0 == want) f=1} END {exit !f}'
}

# bind_key commands|xfwm4 tecla acción
bind_key() {
    local ch=xfce4-keyboard-shortcuts group cur
    if [[ "$1" == commands ]] && ! is_dry && ! has "${3%% *}"; then
        info "Atajo $2 omitido: falta ${3%% *}"; return 0
    fi
    for group in commands xfwm4; do
        cur=$(xf_get $ch "/$group/custom/$2") || continue
        [[ -n "$cur" ]] || continue
        if [[ "$group" == "$1" && "$cur" == "$3" ]]; then return 0; fi
        if [[ "${FORCE_SHORTCUTS:-0}" != 1 ]]; then
            warn "Atajo $2 ya en uso ($cur); lo respeto (--force-shortcuts lo cambia)"; return 0
        fi
        if [[ "$group" != "$1" ]]; then xf_reset $ch "/$group/custom/$2"; fi
    done
    xf_set $ch "/$1/custom/$2" string "$3"
}

# --- Protección -----------------------------------------------------------------
register guardian default "Guardián: repara el escritorio al entrar y ofrece un modo seguro"
mod_guardian_install() {
    apt_ensure libnotify-bin
    install_file "$ROOT_DIR/templates/bin/kc441-guardian" "$HOME/.local/bin/kc441-guardian" 755
    render_file "$ROOT_DIR/templates/autostart/kc441-guardian.desktop" "$HOME/.config/autostart/kc441-guardian.desktop"
}
mod_guardian_before_undo() {
    # Sin él no se podría salir del modo seguro
    [[ -x "$HOME/.local/bin/kc441-guardian" ]] && "$HOME/.local/bin/kc441-guardian" normal >> "$LOG_FILE" 2>&1
    return 0
}

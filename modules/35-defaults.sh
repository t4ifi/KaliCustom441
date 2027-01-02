# shellcheck shell=bash
# Navegador y terminal predeterminados. Quitan programas: siempre se instala y
# configura primero el sustituto, y APT simula la eliminación antes de hacerla.

register browser default "LibreWolf como navegador predeterminado (quita Firefox)"
mod_browser_install() {
    local m types=(x-scheme-handler/http x-scheme-handler/https text/html application/xhtml+xml)
    local change=0 pkgs=()
    if ! pkg_installed librewolf; then
        if ! grep -rqsE '(repo|deb)\.librewolf\.net' /etc/apt/sources.list /etc/apt/sources.list.d; then
            need_root
            install_sys_file "$ROOT_DIR/templates/apt/librewolf.asc" /etc/apt/keyrings/librewolf.asc 644
            install_sys_file "$ROOT_DIR/templates/apt/librewolf.sources" /etc/apt/sources.list.d/librewolf.sources 644
            if ! is_dry; then rm -f "$RUN_DIR/.apt-updated"; fi     # hay un repositorio nuevo
        fi
        apt_ensure librewolf
    fi
    apt_ensure xdg-utils
    # El paquete vacío con el nombre anterior se sustituye por el actual
    if pkg_installed kalicustom441-no-firefox && ! no_firefox_placeholder; then
        warn "Se conserva kalicustom441-no-firefox, que cumple la misma función"
    fi

    # XFCE (exo-open), enlaces de otras aplicaciones (xdg) y alternativas de Debian
    install_file "$ROOT_DIR/templates/helpers/librewolf.desktop" "$HOME/.local/share/xfce4/helpers/librewolf.desktop"
    ensure_block "$HOME/.config/xfce4/helpers.rc" navegador fin "#" "" "WebBrowser=librewolf"
    for m in "${types[@]}"; do
        [[ "$(xdg-mime query default "$m" 2>/dev/null)" == librewolf.desktop ]] || change=1
    done
    if (( change )) && is_dry; then sim "abrir los enlaces web con LibreWolf"
    elif (( change )); then
        record_file "$HOME/.config/mimeapps.list"
        run "Abrir los enlaces web con LibreWolf" xdg-mime default librewolf.desktop "${types[@]}"
    fi
    set_alternative x-www-browser /usr/bin/librewolf
    set_alternative gnome-www-browser /usr/bin/librewolf
    menu_favorite firefox-esr.desktop librewolf.desktop

    mapfile -t pkgs < <(dpkg-query -W -f='${db:Status-Abbrev}\t${Package}\n' 'firefox*' 2>/dev/null |
        awk -F'\t' '$1 ~ /^ii/ && $2 ~ /^firefox(-esr)?(-l10n-.+)?$/ {print $2}')
    (( ${#pkgs[@]} )) || { log "Firefox no está instalado"; return 0; }
    if { ! is_kali || no_firefox_placeholder; } && apt_remove 'firefox(-esr)?(-l10n-.+)?' "${pkgs[@]}"; then
        info "Tu perfil de Firefox (marcadores, contraseñas) sigue en ~/.mozilla"
    else
        warn "LibreWolf ya es el navegador predeterminado, pero Firefox sigue instalado"
    fi
}

# kali-desktop-core depende de Firefox: sin esto, APT quitaría los metapaquetes
# del escritorio y un «autoremove» posterior podría desmontar XFCE.
no_firefox_placeholder() {
    local name=nexorasys-no-firefox dir="$CACHE_DIR/no-firefox"
    if pkg_installed "$name"; then return 0; fi
    if is_dry; then sim "instalar $name (paquete vacío que protege el escritorio)"; return 0; fi
    need_root || return 1
    rm -rf -- "$dir" && mkdir -p -- "$dir/root/DEBIAN" || return 1
    cp -- "$ROOT_DIR/templates/apt/no-firefox.control" "$dir/root/DEBIAN/control" || return 1
    run "Crear $name" dpkg-deb --root-owner-group --build "$dir/root" "$dir/$name.deb" || return 1
    run "Instalar $name" sudo dpkg -i "$dir/$name.deb" || return 1
    record_pkg "$name"
}

register terminals default "Kitty como terminal predeterminada (deja solo kitty y la principal del sistema)"
mod_terminals_install() {
    local p main pkgs=() left=()
    main=$(main_terminal)      # QTerminal en Kali, xfce4-terminal en Debian
    apt_ensure kitty "$main"
    ensure_block "$HOME/.config/xfce4/helpers.rc" terminal fin "#" "" "TerminalEmulator=kitty"
    set_alternative x-terminal-emulator /usr/bin/kitty
    if is_kali; then menu_favorite xfce4-terminal-emulator.desktop qterminal.desktop; fi

    # Zellij se anuncia como terminal, pero es un multiplexor: se respeta
    mapfile -t pkgs < <(dpkg-query -W -f='${db:Status-Abbrev}\t${Package}\t${Provides}\n' 2>/dev/null |
        awk -F'\t' -v main="$main" '$1 ~ /^ii/ && $2 != main && $2 !~ /^(kitty|zellij)$/ &&
            ($3 ~ /(^|[ ,])x-terminal-emulator($|[ ,(])/ || $2 ~ /^(guake|tilda)$/) {print $2}')
    for p in "${pkgs[@]}"; do
        # De una en una: si otro programa necesita alguna, las demás se quitan igual
        apt_remove "$p|nautilus-extension-gnome-terminal|xfce4-terminal-theme-selector" "$p" || left+=("$p")
    done
    if (( ${#left[@]} )); then warn "Siguen instaladas porque otros programas las necesitan: ${left[*]}"; fi
    # Las versiones anteriores tenían un componente para xfce4-terminal
    if ! is_dry && ! pkg_installed xfce4-terminal; then rm -f -- "$LEDGER_DIR/xfce4-terminal.tsv"; fi
}

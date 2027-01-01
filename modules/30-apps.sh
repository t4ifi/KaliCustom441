# shellcheck shell=bash
# Terminal, shell y aplicaciones

register tools default "Herramientas de consola (bat, lsd, feh, ranger, xclip...)"
mod_tools_install() {
    # Opcionales: que falte uno en los repositorios no impide instalar el resto
    apt_ensure --optional bat lsd fzf feh scrot scrub xclip ranger acpi imagemagick cmatrix vim \
        "plocate|mlocate|locate" libnotify-bin mugshot
}

register zsh default "ZSH con Powerlevel10k, plugins, alias y funciones"
P10K_URL=https://github.com/romkatv/powerlevel10k.git
P10K_COMMIT=35833ea15f14b71dbcebc7e54c104d8d56ca5268      # v1.20.0
p10k_source() { git_fetch "$P10K_URL" "$P10K_COMMIT" powerlevel10k; }
mod_zsh_install() {
    local rc="$HOME/.zshrc"
    apt_ensure zsh zsh-syntax-highlighting zsh-autosuggestions
    if [[ -f "$HOME/.powerlevel10k/powerlevel10k.zsh-theme" ]]; then
        log "Powerlevel10k ya está instalado"
    else
        p10k_source
        if is_dry; then sim "copiar Powerlevel10k a ~/.powerlevel10k"
        else
            rm -rf "$CACHE_DIR/p10k-export"; mkdir -p "$CACHE_DIR/p10k-export"
            git -C "$FETCHED_DIR" archive HEAD | tar -xf - -C "$CACHE_DIR/p10k-export"
            install_tree "$CACHE_DIR/p10k-export" "$HOME/.powerlevel10k"
            rm -rf "$CACHE_DIR/p10k-export"
        fi
    fi
    install_file "$ROOT_DIR/Config/zsh/p10k.zsh" "$HOME/.p10k.zsh"
    install_file "$ROOT_DIR/templates/zsh/kalicustom441.zsh" "$KC_CONFIG/zshrc.zsh"

    # El instalador antiguo reemplazaba .zshrc entero: con nuestros bloques encima
    # se cargaría todo dos veces. Se parte de la plantilla de Kali, con backup.
    if grep -qs '^# Fix the Java Problem' "$rc" && [[ -f /etc/skel/.zshrc ]]; then
        warn "Tu ~/.zshrc es el que puso el instalador antiguo"
        if is_dry; then sim "sustituir ~/.zshrc por el de Kali, con backup"
        elif confirm "¿Sustituirlo por el de Kali? Si añadiste líneas propias, quedarán en el backup"; then
            FORCE=1 install_file /etc/skel/.zshrc "$rc"
        else
            warn "~/.zshrc se queda como está; no se añaden los bloques nuevos"; return 0
        fi
    fi
    ensure_block "$rc" inicio inicio "#" "" \
'if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi'
    ensure_block "$rc" fin fin "#" "" \
'[[ -r "$HOME/.config/kalicustom441/zshrc.zsh" ]] && source "$HOME/.config/kalicustom441/zshrc.zsh"'
    if [[ "$(getent passwd "$UID" | cut -d: -f7)" != */zsh ]]; then
        info "Tu shell no es zsh. Para cambiarla: chsh -s $(command -v zsh || echo /usr/bin/zsh)"
    fi
}
mod_zsh_verify() { zsh -n "$HOME/.zshrc" && zsh -n "$KC_CONFIG/zshrc.zsh"; }

register kitty default "Terminal Kitty"
mod_kitty_install() {
    apt_ensure kitty
    install_file "$ROOT_DIR/Config/kitty/color.ini" "$HOME/.config/kitty/color.ini"
    install_file "$ROOT_DIR/Config/kitty/kitty.conf" "$HOME/.config/kitty/kalicustom441.conf"
    ensure_block "$HOME/.config/kitty/kitty.conf" kitty fin "#" "" "include kalicustom441.conf"
}

register rofi default "Lanzador Rofi con tema Nord"
mod_rofi_install() {
    apt_ensure rofi
    install_file "$ROOT_DIR/Config/rofi/nord.rasi" "$HOME/.config/rofi/themes/nord.rasi"
}

register xfce4-terminal default "Colores Everblush para xfce4-terminal"
mod_xfce4_terminal_install() {
    local ver c=xfce4-terminal
    apt_ensure xfce4-terminal
    need_xfconf
    ver=$(pkg_version xfce4-terminal)
    if [[ -n "$ver" ]] && dpkg --compare-versions "$ver" lt 1.1; then
        warn "xfce4-terminal $ver no usa xfconf; no se cambian sus colores"; return 0
    fi
    xf_set $c /color-foreground string "#dcdcdc"
    xf_set $c /color-background string "#2c2c2c"
    xf_set $c /color-cursor string "#dcdcdc"
    xf_set $c /color-palette string "rgb(34,41,43);rgb(224,110,110);rgb(140,207,126);rgb(229,199,107);rgb(108,208,202);rgb(196,127,213);rgb(103,176,232);rgb(179,185,184);rgb(112,144,128);rgb(220,163,163);rgb(114,213,163);rgb(240,223,175);rgb(148,191,243);rgb(236,147,211);rgb(147,224,227);rgb(255,255,255)"
    xf_set $c /font-use-system bool false
    xf_set $c /font-name string "JetBrainsMono Nerd Font 10"
    xf_set $c /misc-cursor-shape string TERMINAL_CURSOR_SHAPE_UNDERLINE
    xf_set $c /misc-cursor-blinks bool true
    xf_set $c /misc-menubar-default bool false
    xf_set $c /scrolling-bar string TERMINAL_SCROLLBAR_NONE
}

register neofetch default "Neofetch con el logo del proyecto"
mod_neofetch_install() {
    apt_ensure --optional neofetch
    install_file "$ROOT_DIR/Components/neofetch/idk.txt" "$HOME/.config/neofetch/idk.txt"
    render_file "$ROOT_DIR/Components/neofetch/config.conf" "$HOME/.config/neofetch/config.conf"
}

register kvantum default "Tema Kvantum Everblush para aplicaciones Qt"
mod_kvantum_install() {
    apt_ensure --optional "qt-style-kvantum|qt5-style-kvantum"
    install_tree "$ROOT_DIR/Components/Kvantum/Everblush" "$HOME/.config/Kvantum/Everblush"
    install_file "$ROOT_DIR/Components/Kvantum/kvantum.kvconfig" "$HOME/.config/Kvantum/kvantum.kvconfig"
}

register scripts default "Scripts screenshot, whichSystem.py y utilidades de objetivo"
mod_scripts_install() {
    local f
    install_file "$ROOT_DIR/scripts/screenshot" "$HOME/.local/bin/screenshot" 755
    install_file "$ROOT_DIR/scripts/whichSystem.py" "$HOME/.local/bin/whichSystem.py" 755
    for f in ethernet_status.sh htb_status.sh htb_target.sh; do
        install_file "$ROOT_DIR/Config/bin/$f" "$HOME/.config/bin/$f" 755
    done
    # «target» son datos del usuario: nunca se sobrescribe
    [[ -e "$HOME/.config/bin/target" ]] || install_file "$ROOT_DIR/Config/bin/target" "$HOME/.config/bin/target"
}

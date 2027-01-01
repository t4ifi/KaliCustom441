# shellcheck shell=bash
# Aspecto: fuentes, tema GTK, iconos, cursores y fondos. Todo en el HOME, sin root.

register fonts default "Fuentes Hack, JetBrainsMono, Roboto, Rubik, Cousine, Iosevka y feather"
mod_fonts_install() {
    local dir="$HOME/.local/share/fonts"
    install_tree "$ROOT_DIR/Components/fonts" "$dir/KaliCustom441"
    install_tree "$ROOT_DIR/fonts/HNF" "$dir/KaliCustom441-Hack"
    apt_ensure fontconfig
    run "Actualizar la caché de fuentes" fc-cache -f "$dir"
    need_xfconf
    xf_set xsettings /Gtk/FontName string "Roboto 10"
    xf_set xsettings /Gtk/MonospaceFontName string "JetBrainsMono Nerd Font Mono 10"
}
mod_fonts_verify() { [[ "$(fc-list : family)" == *"Hack Nerd Font Mono"* ]] || { error "Fuentes no detectadas"; return 1; }; }

register gtk-theme default "Tema GTK Everblush y estilos del panel"
mod_gtk_theme_install() {
    install_tree "$ROOT_DIR/Components/GTK-XFWM-Everblush-Theme/Everblush" "$HOME/.themes/Everblush"
    install_file "$ROOT_DIR/Components/gtk-3.0/gtk.css" "$HOME/.config/gtk-3.0/kalicustom441.css"
    # @import debe ir al principio de la hoja de estilos
    ensure_block "$HOME/.config/gtk-3.0/gtk.css" css inicio "/*" " */" '@import url("kalicustom441.css");'
    ensure_block "$HOME/.Xresources" colores fin "!" "" "$(sed 's/\r$//' "$ROOT_DIR/Components/home-config/.Xresources")"
    need_xfconf
    xf_set xsettings /Net/ThemeName string Everblush
}

register icons default "Iconos Nordzy-cyan-dark-MOD"
mod_icons_install() {
    local dst="$HOME/.local/share/icons/Nordzy-cyan-dark-MOD"
    install_tree "$ROOT_DIR/Components/Nordzy-cyan-dark-MOD" "$dst"
    if has gtk-update-icon-cache; then
        run "Regenerar la caché de iconos" gtk-update-icon-cache -f -t -q "$dst" ||
            { warn "Sin caché de iconos: funcionará algo más lento"; rm -f -- "$dst/icon-theme.cache"; }
    elif ! is_dry; then
        rm -f -- "$dst/icon-theme.cache"   # la del repositorio está desfasada
    fi
    need_xfconf
    xf_set xsettings /Net/IconThemeName string Nordzy-cyan-dark-MOD
}

register cursors default "Cursores Radioactive-nord"
CURSORS_URL=https://github.com/alvatip/Radioactive-nord.git
CURSORS_COMMIT=4208b73436465e02ec600785a707698e43cc1570   # el mismo que fija el repositorio
cursors_source() {
    if [[ -f "$ROOT_DIR/Radioactive-nord/Radioactive-nord/index.theme" ]]; then
        FETCHED_DIR="$ROOT_DIR/Radioactive-nord"
    else
        git_fetch "$CURSORS_URL" "$CURSORS_COMMIT" Radioactive-nord
    fi
}
mod_cursors_install() {
    cursors_source
    if is_dry && [[ ! -d "$FETCHED_DIR" ]]; then
        sim "copiar los cursores a ~/.icons y activarlos"; return 0
    fi
    install_tree "$FETCHED_DIR/Radioactive-nord" "$HOME/.icons/Radioactive-nord"
    install_tree "$FETCHED_DIR/Radioactive-white" "$HOME/.icons/Radioactive-white"
    need_xfconf
    xf_set xsettings /Gtk/CursorThemeName string Radioactive-nord
}

register wallpapers default "Fondos de pantalla"
mod_wallpapers_install() {
    local dir="$HOME/.local/share/wallpapers" props=() p out
    install_tree "$ROOT_DIR/Components/wallpapers" "$dir"
    need_xfconf
    # Solo los monitores de ESTE equipo: los que ya conoce xfdesktop y los conectados
    while IFS= read -r p; do [[ -n "$p" ]] && props+=("${p%/last-image}"); done < <(
        xfconf-query -c xfce4-desktop -l 2>/dev/null | grep -E '^/backdrop/screen0/.+/workspace[0-9]+/last-image$')
    if has xrandr; then
        while IFS= read -r out; do
            for p in 0 1 2 3; do props+=("/backdrop/screen0/monitor$out/workspace$p"); done
        done < <(xrandr --query 2>/dev/null | awk '$2=="connected" {print $1}')
    fi
    (( ${#props[@]} )) || { warn "No se detectaron monitores; elige el fondo en Ajustes > Escritorio"; return 0; }
    while IFS= read -r p; do
        xf_set xfce4-desktop "$p/last-image" string "$dir/mechanic-keyboard.png"
        xf_set xfce4-desktop "$p/image-style" int 5
    done < <(printf '%s\n' "${props[@]}" | sort -u)
}

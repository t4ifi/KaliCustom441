# shellcheck shell=bash
# Componentes que escriben fuera del HOME, y extras opcionales

register lightdm default "Pantalla de inicio de sesión con Everblush"
mod_lightdm_install() {
    local conf=/etc/lightdm/lightdm-gtk-greeter.conf tmp cursor=""
    if ! pkg_installed lightdm-gtk-greeter || [[ ! -f "$conf" ]]; then
        warn "lightdm-gtk-greeter no está instalado; no se toca la pantalla de inicio"; return 0
    fi
    need_root
    # El greeter se ejecuta con otro usuario: no puede leer temas de tu HOME
    install_sys_tree "$ROOT_DIR/Components/GTK-XFWM-Everblush-Theme/Everblush" /usr/share/themes/Everblush
    install_sys_tree "$ROOT_DIR/Components/Nordzy-cyan-dark-MOD" /usr/share/icons/Nordzy-cyan-dark-MOD
    if ! is_dry; then
        run "Regenerar la caché de iconos del sistema" sudo gtk-update-icon-cache -f -t -q \
            /usr/share/icons/Nordzy-cyan-dark-MOD ||
            as_root rm -f /usr/share/icons/Nordzy-cyan-dark-MOD/icon-theme.cache
    fi
    if [[ -d "$HOME/.icons/Radioactive-nord" ]]; then
        install_sys_tree "$HOME/.icons/Radioactive-nord" /usr/share/icons/Radioactive-nord
        cursor=Radioactive-nord
    fi
    tmp=$(mktemp)
    python3 - "$conf" "$cursor" > "$tmp" <<'PY'
import re, sys
want = {"theme-name": "Everblush", "icon-theme-name": "Nordzy-cyan-dark-MOD", "background": "#232a2d"}
if sys.argv[2]:
    want["cursor-theme-name"] = sys.argv[2]
out, section, seen = [], None, False
def flush():
    out.extend(f"{k} = {v}" for k, v in want.items())
    want.clear()
for line in open(sys.argv[1], encoding="utf-8").read().splitlines():
    header = re.match(r"\s*\[(.+)\]\s*$", line)
    if header:
        if section == "greeter":
            flush()
        section = header.group(1)
        seen = seen or section == "greeter"
    key = re.match(r"\s*([\w-]+)\s*=", line)
    if section == "greeter" and key and key.group(1) in want:
        line = f"{key.group(1)} = {want.pop(key.group(1))}"
    out.append(line)
if not seen:
    out.append("[greeter]")
flush()
print("\n".join(out))
PY
    install_sys_file "$tmp" "$conf" 644
    rm -f "$tmp"
    info "LightDM no se reinicia: lo verás al cerrar sesión"
}

register root-zsh optional "El mismo prompt para root, con copias propias de root"
mod_root_zsh_install() {
    local tmp out
    if is_dry; then sim "instalar Powerlevel10k y su configuración en /root"; return 0; fi
    need_root
    p10k_source
    if ! as_root test -f /root/.powerlevel10k/powerlevel10k.zsh-theme; then
        rm -rf "$CACHE_DIR/p10k-export"; mkdir -p "$CACHE_DIR/p10k-export"
        git -C "$FETCHED_DIR" archive HEAD | tar -xf - -C "$CACHE_DIR/p10k-export"
        install_sys_tree "$CACHE_DIR/p10k-export" /root/.powerlevel10k
        rm -rf "$CACHE_DIR/p10k-export"
    fi
    install_sys_file "$ROOT_DIR/Config/zsh/p10k-root.zsh" /root/.p10k.zsh 644
    tmp=$(mktemp -d)
    mkdir "$tmp/conf"
    cp "$ROOT_DIR/templates/zsh/nexorasys.zsh" "$tmp/conf/zshrc.zsh"
    if ! as_root cmp -s "$tmp/conf/zshrc.zsh" /root/.config/nexorasys/zshrc.zsh; then
        install_sys_tree "$tmp/conf" /root/.config/nexorasys
    fi
    if as_root test -L /root/.zshrc || ! as_root test -f /root/.zshrc; then
        cp "$(skel_zshrc)" "$tmp/zshrc"      # nunca un enlace a un archivo del usuario
    else
        as_root cat /root/.zshrc > "$tmp/zshrc"
    fi
    out="$tmp/zshrc.new"
    _block_render "$tmp/zshrc" fin fin "#" "" \
'[[ -r "$HOME/.config/nexorasys/zshrc.zsh" ]] && source "$HOME/.config/nexorasys/zshrc.zsh"' > "$out"
    install_sys_file "$out" /root/.zshrc 644
    rm -rf "$tmp"
    if as_root test -d /root/.config/kalicustom441; then      # nombre anterior
        record_sys /root/.config/kalicustom441
        as_root rm -rf -- /root/.config/kalicustom441
    fi
}

register findex optional "Lanzador Findex (experimental; se compila). Rofi ya cubre esta función"
FINDEX_URL=https://github.com/mdgaziur/findex.git
FINDEX_COMMIT=2b03ed03dbd6951a262d9975bef1c63be0dc1db4     # v0.8.3
mod_findex_install() {
    local b="$HOME/.local/bin" f
    if [[ ! -x "$b/findex" ]]; then
        apt_ensure build-essential pkg-config cargo libgtk-3-dev libkeybinder-3.0-dev
        git_fetch "$FINDEX_URL" "$FINDEX_COMMIT" findex
        cargo_build "$FETCHED_DIR"
        for f in findex findex-daemon; do
            if is_dry; then sim "instalar $f en $b"
            else install_file "$FETCHED_DIR/target/release/$f" "$b/$f" 755; fi
        done
    fi
    install_file "$ROOT_DIR/Components/findex/settings.toml" "$HOME/.config/findex/settings.toml"
    install_file "$ROOT_DIR/Components/findex/style.css" "$HOME/.config/findex/style.css"
    render_file "$ROOT_DIR/templates/autostart/nexora-findex.desktop" "$HOME/.config/autostart/nexora-findex.desktop"
}

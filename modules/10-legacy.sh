# shellcheck shell=bash
# Repara lo que dejó el instalador antiguo. En un sistema limpio no hace nada.
register legacy default "Reparar restos del instalador antiguo (permisos, atajos, .profile)"

legacy_present() {
    [[ -d "$HOME/.config/xfce4-00" || -d /opt/kitty || -d /usr/share/zsh-sudo ||
       -e /usr/local/bin/whichSystem.py || -e /usr/bin/i3lock-everblush ]]
}

mod_legacy_install() {
    local p paths=() count tmp key value

    # 1. Archivos de root dentro del HOME
    for p in .config .local .themes .icons .assets .powerlevel10k .cargo .zshrc .p10k.zsh \
             .profile .Xresources Wallpaper ScreenShots genmon-scripts; do
        [[ -e "$HOME/$p" ]] && paths+=("$HOME/$p")
    done
    count=0
    if (( ${#paths[@]} )); then
        count=$(find "${paths[@]}" -xdev -user root -print 2>/dev/null | tee -a "$LOG_FILE" | wc -l) || true
    fi
    if (( count > 0 )); then
        if is_dry; then sim "devolver a tu usuario $count archivos de root en HOME"
        elif [[ "${NO_ROOT:-0}" == 1 ]]; then warn "$count archivos de tu HOME son de root; repite sin --no-root"
        else
            need_root
            find "${paths[@]}" -xdev -user root -print0 2>/dev/null |
                sudo xargs -0 -r chown -h "$UID:$(id -g)" --
            ok "$count archivos de root devueltos a tu usuario"
        fi
    fi

    # 2. Mayúscula+S y Mayúscula+L como atajos globales impedían escribir S y L
    if have_xfconf; then
        for key in s l; do
            value=$(xf_get xfce4-keyboard-shortcuts "/commands/custom/<Shift>$key") || continue
            if [[ "$value" == *eww* || "$value" == *i3lock* ]]; then
                xf_reset xfce4-keyboard-shortcuts "/commands/custom/<Shift>$key"
                ok "Atajo Mayúscula+${key^^} eliminado"
            fi
        done
    fi

    # 3. «. ~/.cargo/env» sin comprobar si existe puede cortar el inicio de sesión
    if [[ -f "$HOME/.profile" ]] && grep -qE '^\. "\$HOME/\.cargo/env"' "$HOME/.profile"; then
        tmp=$(mktemp)
        sed -E 's|^\. "\$HOME/\.cargo/env"|[ -f "$HOME/.cargo/env" ] \&\& . "$HOME/.cargo/env"|' \
            "$HOME/.profile" > "$tmp"
        install_file "$tmp" "$HOME/.profile" "$(stat -c %a "$HOME/.profile")"
        rm -f "$tmp"
    fi

    # 4. /root/.zshrc enlazado a un archivo editable por el usuario
    if legacy_present && [[ "${NO_ROOT:-0}" != 1 ]]; then
        if is_dry; then sim "comprobar si /root/.zshrc es un enlace a tu HOME"; return 0; fi
        need_root
        if as_root test -L /root/.zshrc && [[ "$(as_root readlink /root/.zshrc)" == "$HOME"/* ]]; then
            install_sys_file /etc/skel/.zshrc /root/.zshrc 644
            ok "/root/.zshrc ya no depende de un archivo de tu usuario"
        fi
    fi
}

#!/bin/bash
# Prueba el núcleo (archivos, backups, bloques, deshacer) en un HOME temporal.
# No usa sudo, APT ni xfconf reales, y no toca tu configuración.
ROOT_DIR="$(cd -- "$(dirname -- "$(readlink -f -- "$0")")/.." && pwd)" || exit 1
SANDBOX=$(mktemp -d) || exit 1
trap 'rm -rf -- "$SANDBOX"' EXIT
export HOME="$SANDBOX/home"; mkdir -p "$HOME"
unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME XDG_CACHE_HOME DISPLAY DBUS_SESSION_BUS_ADDRESS
set -uo pipefail
KC_CONFIG="$HOME/.config/kalicustom441"; KC_DATA="$HOME/.local/share/kalicustom441"
DRY_RUN=0 ASSUME_YES=1 NO_ROOT=1 FORCE=0
COMPONENTS=(); declare -A COMP_MODE COMP_DESC; register() { :; }
for f in "$ROOT_DIR"/lib/{common,system,state,xfconf,packages}.sh; do source "$f"; done
fails=0
t() { local d="$1"; shift; if "$@"; then echo "  bien   $d"; else echo "  FALLO  $d"; fails=$((fails + 1)); fi; }
quiet() { "$@" >/dev/null 2>&1; }
is() { [[ "$1" == "$2" ]]; }
begin() { RUN_DIR=""; run_begin; CUR_COMP="$1"; }
end() { touch "$LEDGER_DIR/$CUR_COMP.tsv"; run_end; CUR_COMP=main; }
nruns() { find "$BACKUP_DIR" -mindepth 1 -maxdepth 1 -type d | wc -l; }

state_init
src="$SANDBOX/src"; mkdir -p "$src/tree/sub"
echo nuevo > "$src/a"; echo uno > "$src/tree/x"; echo dos > "$src/tree/sub/y"
echo original > "$HOME/a"; printf 'linea del usuario\n' > "$HOME/rc"

echo "Instalar"
begin c1
quiet install_file "$src/a" "$HOME/a"; quiet install_file "$src/a" "$HOME/con espacio/ñ"
quiet install_tree "$src/tree" "$HOME/tree"
quiet ensure_block "$HOME/rc" fin fin "#" "" 'cuerpo v1'
end
t "escribe el archivo" is "$(cat "$HOME/a")" nuevo
t "admite espacios y eñes" test -f "$HOME/con espacio/ñ"
t "copia la carpeta" test -f "$HOME/tree/sub/y"
t "conserva el contenido del usuario" grep -q "linea del usuario" "$HOME/rc"

echo "Reinstalar"
n=$(nruns); begin c1
quiet install_file "$src/a" "$HOME/a"; quiet install_tree "$src/tree" "$HOME/tree"
quiet ensure_block "$HOME/rc" fin fin "#" "" 'cuerpo v1'
end
t "sin cambios no crea backup" is "$(nruns)" "$n"
t "el bloque no se duplica" is "$(grep -c 'cuerpo v1' "$HOME/rc")" 1
echo "editado" > "$HOME/a"; begin c1; quiet install_file "$src/a" "$HOME/a"; end
t "respeta la edición del usuario" is "$(cat "$HOME/a")" editado

echo "Protecciones"
begin c1
t "rechaza rutas fuera de HOME" eval '! quiet install_file "$src/a" "$SANDBOX/fuera"'
t "rechaza rutas con .." eval '! quiet install_file "$src/a" "$HOME/../fuera"'
t "no crea nada fuera" test ! -e "$SANDBOX/fuera"
end

echo "Fallo a mitad"
begin c2; echo previo > "$HOME/b"
quiet install_file "$src/a" "$HOME/b"
quiet rollback_component "$RUN_DIR" c2; run_end; CUR_COMP=main
t "deshace el componente" is "$(cat "$HOME/b")" previo
t "no queda como instalado" eval '! is_installed c2'

echo "Interrupción (proceso muerto)"
begin c3; echo c3 > "$RUN_DIR/current"
quiet install_file "$src/a" "$HOME/b"; RUN_DIR=""; CUR_COMP=main
quiet recover_interrupted
t "la siguiente ejecución lo deshace" is "$(cat "$HOME/b")" previo

echo "Desinstalar"
echo "añadido después" >> "$HOME/rc"
quiet uninstall_component c1
t "recupera el original" is "$(cat "$HOME/a")" original
t "quita lo que no existía" test ! -e "$HOME/tree"
t "quita el bloque" eval '! grep -q "cuerpo v1" "$HOME/rc"'
t "conserva ediciones posteriores" grep -q "añadido después" "$HOME/rc"

echo "Restaurar"
quiet restore_to latest
t "restaurar deshace la desinstalación" is "$(cat "$HOME/a")" editado
t "el componente vuelve a constar" is_installed c1
quiet restore_to original
t "restaurar al original" is "$(cat "$HOME/a")" original
t "sin componentes instalados" eval '! is_installed c1'

echo "Simulación"
DRY_RUN=1 quiet install_file "$src/a" "$HOME/nuevo"
t "--dry-run no escribe" test ! -e "$HOME/nuevo"

echo "Quitar programas (APT, dpkg y sudo simulados)"
stub="$SANDBOX/stub"; mkdir -p "$stub"; export STUB="$stub"
cat > "$stub/sudo" <<'S'
#!/bin/bash
[[ "$1" == -v ]] && exit 0
[[ "$1" == -- ]] && shift
exec "$@"
S
cat > "$stub/apt-get" <<'S'
#!/bin/bash
if [[ "$1" == -s ]]; then cat "$STUB/plan"; else echo "$*" >> "$STUB/calls"; fi
S
cat > "$stub/dpkg-query" <<'S'
#!/bin/bash
exit 1
S
cat > "$stub/update-alternatives" <<'S'
#!/bin/bash
case "$1" in
    --query) printf 'Name: %s\nStatus: auto\nValue: /usr/bin/otro\n' "$2" ;;
    *) echo "alt $*" >> "$STUB/calls" ;;
esac
S
chmod +x "$stub"/*; PATH="$stub:$PATH"; hash -r; NO_ROOT=0
calls() { cat "$stub/calls" 2>/dev/null; }
pat='firefox(-esr)?(-l10n-.+)?'
begin c4
printf 'Remv firefox-esr [1]\nRemv kali-desktop-core [1]\nRemv kali-desktop-xfce [1]\n' > "$stub/plan"
t "no quita Firefox si arrastra el escritorio" eval '! quiet apt_remove "$pat" firefox-esr'
t "en ese caso no llama a APT" test ! -e "$stub/calls"
printf 'Remv firefox-esr [1]\nInst chromium (1)\n' > "$stub/plan"
t "tampoco si APT instalaría otra cosa" eval '! quiet apt_remove "$pat" firefox-esr'
printf 'Remv firefox-esr [1]\nRemv firefox-esr-l10n-es-es [1]\n' > "$stub/plan"
quiet set_alternative x-www-browser /usr/bin/librewolf
t "quita Firefox y sus idiomas" quiet apt_remove "$pat" firefox-esr
t "pide exactamente esos paquetes" grep -qx 'remove -y firefox-esr firefox-esr-l10n-es-es' <(calls)
end
rm -f "$stub/calls"; quiet uninstall_component c4
t "desinstalar reinstala Firefox" grep -q 'install .* firefox-esr$' <(calls)
t "y recupera la alternativa" grep -qx 'alt --auto x-www-browser' <(calls)

echo "Kali y Debian"
OS_ID="" OS_VER=""
os_field() { case "$1" in ID) echo "$OS_ID" ;; VERSION_ID) echo "$OS_VER" ;; esac; }
sys() { OS_ID="$1" OS_VER="$2"; }
sys kali 2026.4;  t "Kali es compatible" is "$(distro_support) $(main_terminal)" "ok qterminal"
sys debian 13;    t "Debian 13 es compatible" is "$(distro_support) $(main_terminal)" "ok xfce4-terminal"
sys debian 12;    t "Debian 12 se rechaza" is "$(distro_support)" antiguo
sys debian "";    t "Debian de pruebas solo avisa" is "$(distro_support)" sin-probar
sys ubuntu 26.04; t "otros sistemas solo avisan" is "$(distro_support)" sin-probar
(
    # Los módulos reales, con APT, xfconf y descargas anulados
    for f in "$ROOT_DIR"/modules/*.sh; do source "$f"; done
    set -e
    need_xfconf() { :; }; xf_set() { :; }; xf_set_array() { :; }; set_alternative() { :; }; menu_favorite() { :; }
    log_pkgs() { printf '%s\n' "$@" >> "$STUB/pkgs"; }; apt_ensure() { log_pkgs "$@"; }
    pkg_available() { return 1; }; pkg_installed() { return 1; }
    apt_remove() { shift; printf 'quitar %s\n' "$@" >> "$STUB/pkgs"; }
    dpkg-query() { case "$*" in
        *firefox*) printf 'ii \tfirefox-esr\n' ;;
        *Provides*) printf 'ii \t%s\tx-terminal-emulator\n' kitty qterminal xfce4-terminal xterm ;; esac; }
    dpkg() { [[ "$2 $3" == "4.1.1-1 lt" ]]; }
    no_firefox_placeholder() { log_pkgs marcador; }
    CUR_COMP=c5; RUN_DIR=""; run_begin
    one() { : > "$STUB/pkgs"; "$@" >/dev/null 2>&1 || true; cp "$STUB/pkgs" "$STUB/$OS_ID-$1"; }
    for s in "kali 2026.4" "debian 13"; do sys $s; one mod_terminals_install; one mod_browser_install; done
    pkg_version() { echo 4.1.1-1; }; genmon_plugin 44115 cpu.sh 2000 >/dev/null 2>&1
    pkg_version() { echo 4.3.0-1; }; genmon_plugin 44117 mem.sh 2000 >/dev/null 2>&1
)
names() (   # qué nombres quedarían partiendo de los indicados
    for f in "$ROOT_DIR"/modules/*.sh; do source "$f"; done
    now="$1"; xf_get() { [[ -n "$now" ]] && printf '%s' "$now"; }; xf_set_array() { shift 3; now="$*"; }
    short_workspace_names; echo "$now"
)
t "los nombres de fábrica pasan a números" is "$(names $'Área de trabajo 1\nÁrea de trabajo 2')" "1 2 3 4 5 6 7 8 9 10"
t "también si no hay nombres guardados" is "$(names "")" "1 2 3 4 5 6 7 8 9 10"
t "los nombres del usuario se respetan" is "$(names $'web\nÁrea de trabajo 2')" $'web\nÁrea de trabajo 2'
t "los números de Kali no cambian" is "$(names $'1\n2')" $'1\n2'
has_line() { grep -qxF -- "$2" "$STUB/$1"; }
t "Kali conserva QTerminal y quita xfce4-terminal" eval 'has_line kali-mod_terminals_install "quitar xfce4-terminal" && ! has_line kali-mod_terminals_install "quitar qterminal"'
t "Debian conserva xfce4-terminal" eval 'has_line debian-mod_terminals_install "quitar xterm" && ! has_line debian-mod_terminals_install "quitar xfce4-terminal"'
t "el paquete que sustituye a Firefox solo va en Kali" eval 'has_line kali-mod_browser_install marcador && ! has_line debian-mod_browser_install marcador'
t "los dos quitan Firefox" eval 'has_line kali-mod_browser_install "quitar firefox-esr" && has_line debian-mod_browser_install "quitar firefox-esr"'
t "genmon antiguo recibe su .rc" grep -q '^Command=.*/genmon/cpu.sh$' "$HOME/.config/xfce4/panel/genmon-44115.rc"
t "genmon actual no lo necesita" test ! -e "$HOME/.config/xfce4/panel/genmon-44117.rc"

echo "Guardián (XFCE simulado)"
bin="$HOME/.local/bin"; mkdir -p "$bin" "$HOME/.config/gtk-3.0" "$HOME/.config/autostart" "$STUB/xf"
cp "$ROOT_DIR/templates/bin/kc441-guardian" "$bin/"
cat > "$bin/xfconf-query" <<'S'
#!/bin/bash
ch="" prop="" vals=() list=0
while (( $# )); do case "$1" in
    -c) ch=$2; shift ;; -p) prop=$2; shift ;; -s) vals+=("$2"); shift ;; -t) shift ;; -l) list=1 ;; esac; shift; done
[[ -e "$STUB/sin-xfconf" ]] && exit 1
(( list )) && { printf '/panels\n/panels/panel-1/size\n/panels/panel-441/size\n'; exit 0; }
f="$STUB/xf/$ch${prop//\//_}"
if (( ${#vals[@]} )); then printf '%s\n' "${vals[@]}" > "$f"; else cat "$f" 2>/dev/null; fi
S
cat > "$bin/pgrep" <<'S'
#!/bin/bash
p="${@: -1}"; [[ " $(cat "$STUB/muertos" 2>/dev/null) " != *" $p "* ]]
S
for c in xfce4-panel notify-send setsid kc441-picom; do printf '#!/bin/bash\necho "%s $*" >> "$STUB/g"\n' $c > "$bin/$c"; done
chmod +x "$bin"/*
x() { cat "$STUB/xf/$1"; }
fill() { echo Everblush > "$STUB/xf/xsettings_Net_ThemeName"; echo 441 > "$STUB/xf/xfce4-panel_panels"
         echo Nordzy > "$STUB/xf/xsettings_Net_IconThemeName"; echo Everblush-xfwm > "$STUB/xf/xfwm4_general_theme"; }
fill; css="$HOME/.config/gtk-3.0/kalicustom441.css"; echo x > "$css"
guard() { DISPLAY=:9 KC441_WAIT=0 quiet sh "$bin/kc441-guardian" "$@"; }
touch "$STUB/sin-xfconf"; guard seguro; rm "$STUB/sin-xfconf"
t "sin xfconf no activa el modo seguro" test -f "$css"
guard seguro
t "modo seguro: vuelve al panel del usuario" is "$(x xfce4-panel_panels)" 1
t "modo seguro: cambia el tema" eval '[[ "$(x xsettings_Net_ThemeName)" != Everblush ]]'
t "modo seguro: retira los estilos" test ! -e "$css"
guard seguro; guard normal
t "modo normal: recupera todo" is "$(x xfce4-panel_panels) $(x xsettings_Net_ThemeName) $(x xsettings_Net_IconThemeName) $(x xfwm4_general_theme) $(cat "$css")" "441 Everblush Nordzy Everblush-xfwm x"
guard inicio; guard inicio; guard inicio
t "con arranques correctos no interviene" is "$(x xfce4-panel_panels)" 441
echo 2 > "$HOME/.local/state/kalicustom441/guardian/arranques"; guard inicio
t "a la tercera sesión fallida, modo seguro" is "$(x xfce4-panel_panels)" 1
guard normal; echo xfce4-panel > "$STUB/muertos"; guard inicio
t "si el panel no arranca, usa el anterior" is "$(x xfce4-panel_panels)" 1

if (( fails )); then echo "RESULTADO: $fails fallos"; exit 1; fi
echo "RESULTADO: correcto"

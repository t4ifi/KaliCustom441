#!/bin/bash
# Validación estática: no instala ni modifica nada.
cd -- "$(dirname -- "$(readlink -f -- "$0")")/.." || exit 1
fail=0
bad() { echo "  FALLO: $*"; fail=1; }

echo "1. Sintaxis"
bash_files=(install.sh lib/*.sh modules/*.sh tests/*.sh Config/bin/*.sh
    Components/xfce4-panel/genmon/*.sh Components/eww/scripts/*)
for f in "${bash_files[@]}"; do bash -n "$f" || bad "$f"; done
for f in templates/bin/* scripts/screenshot Components/i3lock-color-everblush/i3lock-everblush; do sh -n "$f" || bad "$f"; done
if command -v zsh >/dev/null; then zsh -n templates/zsh/nexorasys.zsh || bad "plantilla zsh"; fi
if command -v python3 >/dev/null; then
    python3 -c 'import ast,sys; ast.parse(open(sys.argv[1], encoding="utf-8").read())' scripts/whichSystem.py || bad whichSystem.py
    python3 -c 'import json,sys; json.load(open(sys.argv[1], encoding="utf-8"))' Config/fastfetch/config.jsonc || bad fastfetch
    python3 tests/test_atajos.py || bad "pruebas del editor de atajos"
fi
if command -v shellcheck >/dev/null; then
    shellcheck -S error -s bash install.sh lib/*.sh modules/*.sh || bad shellcheck
else echo "  (shellcheck no instalado: se omite)"; fi

echo "2. Finales de línea"
for f in "${bash_files[@]}" templates/*/* scripts/*; do
    if grep -q $'\r' "$f"; then bad "CRLF en $f"; fi
done

echo "3. Rutas del repositorio citadas en los módulos"
while IFS= read -r p; do [[ -e "$p" ]] || bad "no existe $p"; done < <(
    grep -ohE '\$ROOT_DIR/[A-Za-z0-9_./-]+' modules/*.sh | sed 's|^\$ROOT_DIR/||' |
        grep -vE '^Config/bin/$' | sort -u)
# Carpetas que exige la comprobación previa (preflight)
dirs=$(sed -nE 's/^ *for name in (Components .*); do$/\1/p' lib/system.sh)
[[ -n "$dirs" ]] || bad "no se encontró la lista de carpetas en lib/system.sh"
for p in $dirs; do [[ -d "$p" ]] || bad "preflight exige una carpeta que no existe: $p"; done

echo "4. Prácticas prohibidas"
code=(install.sh lib/*.sh modules/*.sh templates/bin/*)
if grep -nE 'kill +-9|kill +-KILL|pkill +-9|killall' "${code[@]}"; then bad "se matan procesos a la fuerza"; fi
if grep -nE 'curl[^|]*\| *(ba)?sh' "${code[@]}"; then bad "se ejecuta código descargado"; fi
if grep -nE 'sudo +(cp|mv|tee|make|cargo)' "${code[@]}"; then bad "sudo directo: usa as_root"; fi
if grep -rn '/home/kali' "${code[@]}" templates Components/eww \
    Components/neofetch/config.conf Components/xfce4-panel; then bad "rutas de otro usuario"; fi

if git rev-parse >/dev/null 2>&1; then     # solo la migración y su prueba conocen el nombre anterior
    old=$(git grep -lIiE 'kalicustom441|kc441' -- ':!CHANGELOG.md' ':!README.md' ':!lib/migrate.sh' ':!lib/state.sh' \
        ':!modules/35-defaults.sh' ':!modules/50-system.sh' ':!templates/apt/no-firefox.control' ':!tests')
    [[ -z "$old" ]] || bad "queda el nombre anterior en: $old"
fi

echo "5. Componentes"
names=$(grep -ohE '^register [a-z0-9-]+' modules/*.sh | cut -d' ' -f2)
dup=$(sort <<< "$names" | uniq -d); [[ -z "$dup" ]] || bad "componentes repetidos: $dup"
for n in $names; do
    c=$(grep -cE "^mod_${n//-/_}_install\(\)" <(cat modules/*.sh))
    [[ "$c" == 1 ]] || bad "$n tiene $c funciones de instalación"
done

if (( fail )); then echo "RESULTADO: hay fallos"; exit 1; fi
echo "RESULTADO: correcto"

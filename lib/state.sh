# shellcheck shell=bash
# ==============================================================================
# lib/state.sh - Backups, registro de cambios, restauración y desinstalación
#
# Cada ejecución crea  $STATE_DIR/backups/<fecha-hora>/ con:
#   manifest.tsv   un cambio por línea, escrito ANTES de hacer el cambio:
#                  seq <TAB> componente <TAB> tipo <TAB> destino <TAB> dato
#   files/<seq>    copia del original (archivo, enlace o carpeta)
#   ledger-before/ copia de ledger/ al empezar la ejecución
#   status         running | done | undone | snapshot
#   current        componente en curso (para recuperar interrupciones)
#
# $STATE_DIR/ledger/<componente>.tsv apunta al ORIGINAL previo a la primera
# instalación de cada destino. Es lo que usa la desinstalación, de modo que
# reinstalar varias veces nunca pierde el original.
#
# Tipos: file   (HOME, dato: absent | copy)
#        sys    (sistema, dato: absent | tar)
#        xfconf (destino: canal|propiedad, dato: absent | valor GVariant)
#        block  (destino: archivo|etiqueta; bloque dentro de un archivo del usuario)
#        rmpkg  (paquete que se quitó; deshacer lo reinstala)
#        alt    (alternativa de Debian, dato: auto | ruta)
#        pkg    (entrada inerte; los paquetes se anotan en packages.tsv)
# ==============================================================================

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/nexorasys"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/nexorasys"
LEDGER_DIR="$STATE_DIR/ledger"
BACKUP_DIR="$STATE_DIR/backups"
RUN_DIR=""
CUR_COMP="main"

state_init() {
    is_dry && return 0
    mkdir -p "$LEDGER_DIR" "$BACKUP_DIR" "$STATE_DIR/logs" "$CACHE_DIR"
    chmod 700 "$STATE_DIR"
}

# Impide dos instaladores a la vez.
state_lock() {
    is_dry && return 0
    exec 9> "$STATE_DIR/lock"
    flock -n 9 || die "Ya hay otra ejecución de NexoraSys en curso"
}

run_begin() {
    is_dry && return 0
    local id; id=$(date +%Y%m%d-%H%M%S)
    while [[ -e "$BACKUP_DIR/$id" ]]; do sleep 1; id=$(date +%Y%m%d-%H%M%S); done
    RUN_DIR="$BACKUP_DIR/$id"
    mkdir -p "$RUN_DIR/files"
    cp -a "$LEDGER_DIR" "$RUN_DIR/ledger-before"
    : > "$RUN_DIR/manifest.tsv"
    echo "${1:-running}" > "$RUN_DIR/status"
}

run_end() {
    is_dry && return 0
    [[ -n "$RUN_DIR" && -d "$RUN_DIR" ]] || return 0
    rm -f "$RUN_DIR/current"
    if [[ ! -s "$RUN_DIR/manifest.tsv" ]]; then
        rm -rf "$RUN_DIR"          # no cambió nada: no dejar backups vacíos
        RUN_DIR=""
        return 0
    fi
    [[ "$(cat "$RUN_DIR/status")" == running ]] && echo "done" > "$RUN_DIR/status"
    return 0
}

# --- Registro -----------------------------------------------------------------

# _record tipo destino dato -> deja la secuencia en REC_SEQ
_record_seq() { REC_SEQ=$(( $(wc -l < "$RUN_DIR/manifest.tsv") + 1 )); }

_record() {
    local kind="$1" target="$2" data="$3" ledger="$LEDGER_DIR/$CUR_COMP.tsv"
    if [[ "$target" == *$'\t'* || "$target" == *$'\n'* ]]; then
        error "Ruta no admitida: $target"; return 1
    fi
    printf '%s\t%s\t%s\t%s\t%s\n' "$REC_SEQ" "$CUR_COMP" "$kind" "$target" "$data" \
        >> "$RUN_DIR/manifest.tsv"
    # El libro solo guarda la primera vez que se toca cada destino
    if [[ "$(cat "$RUN_DIR/status")" == running ]] &&
       ! awk -F'\t' -v k="$kind" -v t="$target" '$3==k && $4==t {f=1} END {exit !f}' "$ledger" 2>/dev/null
    then
        printf '%s\t%s\t%s\t%s\t%s\n' "$REC_SEQ" "${RUN_DIR##*/}" "$kind" "$target" "$data" >> "$ledger"
    fi
    sync "$RUN_DIR/manifest.tsv" 2>/dev/null || true
}

_assert_home_path() {
    case "$1" in
        "$HOME"/?*) ;;
        *) error "Ruta fuera de HOME rechazada: $1"; return 1 ;;
    esac
    [[ "$1" != *"/../"* && "$1" != */.. ]] || { error "Ruta no normalizada: $1"; return 1; }
}

# Solo estas rutas del sistema pueden escribirse o borrarse.
_assert_sys_path() {
    [[ "$1" != *"/../"* && "$1" != */.. ]] || { error "Ruta no normalizada: $1"; return 1; }
    case "$1" in
        /usr/share/themes/?*|/usr/share/icons/?*|/opt/findex|/etc/lightdm/lightdm-gtk-greeter.conf) ;;
        /etc/apt/keyrings/librewolf.asc|/etc/apt/sources.list.d/librewolf.sources) ;;
        /root/.zshrc|/root/.p10k.zsh|/root/.powerlevel10k|/root/.config/nexorasys) ;;
        /root/.config/kalicustom441) ;;      # nombre anterior del proyecto
        *) error "Ruta de sistema no permitida: $1"; return 1 ;;
    esac
}

# record_file ruta [etiqueta] : guarda el estado actual de una ruta del HOME.
# Con etiqueta, al deshacer solo se revierte ese bloque y no el archivo entero.
record_file() {
    local target="$1" kind=file key="$1"
    [[ -n "${2:-}" ]] && { kind=block; key="$1|$2"; }
    _assert_home_path "$target" || return 1
    _record_seq
    if [[ -e "$target" || -L "$target" ]]; then
        cp -a -- "$target" "$RUN_DIR/files/$REC_SEQ" || return 1
        _record "$kind" "$key" copy
    else
        _record "$kind" "$key" absent
    fi
}

record_sys() {
    local target="$1"
    _assert_sys_path "$target" || return 1
    _record_seq
    if as_root test -e "$target" || as_root test -L "$target"; then
        # tar conserva propietario y permisos aunque el backup sea del usuario
        as_root tar -C / -cf - "${target#/}" > "$RUN_DIR/files/$REC_SEQ" || return 1
        _record sys "$target" tar
    else
        _record sys "$target" absent
    fi
}

record_pkg() { printf '%s\t%s\n' "$CUR_COMP" "$1" >> "$STATE_DIR/packages.tsv"; }

# --- Ediciones del usuario -----------------------------------------------------
# Se anota la firma del ORIGEN instalado en cada destino. Si al reinstalar el
# origen es el mismo pero el destino difiere, lo editó el usuario: se respeta.
# Con --force se vuelve a instalar (con backup, como siempre).

_mark_file() { printf '%s/marks/%s' "$STATE_DIR" "$(printf '%s' "$1" | sha256sum | cut -c1-32)"; }
_mark_set()  { mkdir -p "$STATE_DIR/marks"; printf '%s\n' "$2" > "$(_mark_file "$1")"; }
_mark_clear() { rm -f -- "$(_mark_file "$1")"; }

# user_edited destino firma_origen
user_edited() {
    [[ "${FORCE:-0}" != 1 && -e "$1" ]] || return 1
    [[ "$(cat "$(_mark_file "$1")" 2>/dev/null)" == "$2" ]]
}

# --- Escritura de archivos ------------------------------------------------------

# install_file origen destino [modo] : idempotente y atómico
install_file() {
    local src="$1" dst="$2" mode="${3:-644}" tmp sig=""
    [[ -f "$src" ]] || { error "No existe el archivo de origen: $src"; return 1; }
    _assert_home_path "$dst" || return 1
    if [[ -f "$dst" && ! -L "$dst" ]] && cmp -s -- "$src" "$dst" &&
       [[ "$(stat -c %a "$dst")" == "$mode" ]]; then
        if ! is_dry && [[ -z "${BLOCK_TAG:-}" ]]; then _mark_set "$dst" "$(sha256sum < "$src" | cut -d' ' -f1)"; fi
        log "Sin cambios: $dst"; return 0
    fi
    if [[ -z "${BLOCK_TAG:-}" ]]; then
        sig=$(sha256sum < "$src" | cut -d' ' -f1)
        user_edited "$dst" "$sig" && { info "Conservo tus cambios en $dst (--force lo reinstala)"; return 0; }
    fi
    if is_dry; then sim "escribir $dst"; return 0; fi
    record_file "$dst" "${BLOCK_TAG:-}" || return 1
    mkdir -p -- "$(dirname "$dst")" || return 1
    tmp=$(mktemp -- "$(dirname "$dst")/.nexora.XXXXXX") || return 1
    if ! { cat -- "$src" > "$tmp" && chmod "$mode" "$tmp"; }; then rm -f -- "$tmp"; return 1; fi
    if [[ -d "$dst" && ! -L "$dst" ]]; then rm -rf -- "$dst" || return 1; fi
    mv -fT -- "$tmp" "$dst" || return 1
    if [[ -n "$sig" ]]; then _mark_set "$dst" "$sig"; fi
    ok "Escrito $dst"
}

# render_file origen destino [modo] : como install_file, sustituyendo @HOME@,
# @CONFIG@, @DATA@ y las variables extra VAR=valor indicadas en RENDER_VARS.
render_file() {
    local tmp rc=0
    tmp=$(mktemp) || return 1
    render_to "$1" > "$tmp" && install_file "$tmp" "$2" "${3:-644}" || rc=$?
    rm -f -- "$tmp"
    return "$rc"
}

render_to() {
    python3 - "$1" "HOME=$HOME" "CONFIG=$NX_CONFIG" "DATA=$NX_DATA" "${RENDER_VARS[@]}" <<'PY'
import sys
text = open(sys.argv[1], encoding="utf-8", newline="").read().replace("\r\n", "\n")
for pair in sys.argv[2:]:
    key, _, value = pair.partition("=")
    text = text.replace("@" + key + "@", value)
sys.stdout.buffer.write(text.encode("utf-8"))
PY
}
RENDER_VARS=()

# Firma de una carpeta: nombres, tamaños y enlaces. Rápida incluso con 38.000
# iconos. Se ignora la caché de iconos, que se regenera.
tree_signature() {
    ( cd -- "$1" 2>/dev/null &&
      find . \( -type f -o -type l \) ! -name icon-theme.cache -printf '%P\t%s\t%l\n' |
      LC_ALL=C sort | sha256sum | cut -d' ' -f1 )
}

# Carpetas pequeñas: además se compara el contenido.
tree_equal() {
    [[ -d "$2" ]] || return 1
    [[ "$(tree_signature "$1")" == "$(tree_signature "$2")" ]] || return 1
    (( $(find "$1" -type f | head -n 501 | wc -l) > 500 )) || diff -rq -x icon-theme.cache -- "$1" "$2" >/dev/null 2>&1
}

# install_tree origen destino : sustituye la carpeta completa de forma segura
install_tree() {
    local src="$1" dst="$2" tmp sig
    [[ -d "$src" ]] || { error "No existe la carpeta de origen: $src"; return 1; }
    _assert_home_path "$dst" || return 1
    sig=$(tree_signature "$src")
    if [[ ! -L "$dst" ]] && tree_equal "$src" "$dst"; then
        if ! is_dry; then _mark_set "$dst" "$sig"; fi
        log "Sin cambios: $dst"; return 0
    fi
    user_edited "$dst" "$sig" && { info "Conservo tus cambios en $dst (--force lo reinstala)"; return 0; }
    if is_dry; then sim "copiar carpeta a $dst"; return 0; fi
    mkdir -p -- "$(dirname "$dst")" || return 1
    tmp=$(mktemp -d -- "$(dirname "$dst")/.nexora.XXXXXX") || return 1
    if ! { cp -r -- "$src/." "$tmp/" && chmod -R u+rwX,go+rX,go-w "$tmp"; }; then rm -rf -- "$tmp"; return 1; fi
    record_file "$dst" || { rm -rf -- "$tmp"; return 1; }
    rm -rf -- "$dst" && mv -T -- "$tmp" "$dst" || return 1
    _mark_set "$dst" "$sig"
    ok "Instalado $dst"
}

install_sys_file() {
    local src="$1" dst="$2" mode="${3:-644}"
    _assert_sys_path "$dst" || return 1
    if is_dry; then sim "escribir $dst (root)"; return 0; fi
    if as_root cmp -s -- "$src" "$dst" && ! as_root test -L "$dst"; then log "Sin cambios: $dst"; return 0; fi
    record_sys "$dst" || return 1
    as_root mkdir -p -- "$(dirname "$dst")" || return 1
    # Copia junto al destino y renombra: nunca queda un archivo a medias
    as_root install -o root -g root -m "$mode" -- "$src" "$dst.nexora-new" || return 1
    as_root mv -fT -- "$dst.nexora-new" "$dst" || return 1
    ok "Escrito $dst"
}

install_sys_tree() {
    local src="$1" dst="$2"
    [[ -d "$src" ]] || { error "No existe la carpeta de origen: $src"; return 1; }
    _assert_sys_path "$dst" || return 1
    if [[ ! -L "$dst" ]] && tree_equal "$src" "$dst"; then log "Sin cambios: $dst"; return 0; fi
    if is_dry; then sim "copiar carpeta a $dst (root)"; return 0; fi
    as_root rm -rf -- "$dst.nexora-new" || return 1
    as_root mkdir -p -- "$(dirname "$dst")" || return 1
    as_root cp -r --no-preserve=ownership,mode -- "$src" "$dst.nexora-new" || return 1
    as_root chmod -R u+rwX,go+rX,go-w "$dst.nexora-new" || return 1
    record_sys "$dst" || return 1
    as_root rm -rf -- "$dst" && as_root mv -T -- "$dst.nexora-new" "$dst" || return 1
    ok "Instalado $dst"
}

# _block_render archivo etiqueta inicio|fin prefijo sufijo contenido
# Imprime el archivo con el bloque insertado o actualizado.
_block_render() {
    python3 - "$@" <<'PY'
import os, sys
path, tag, where, pre, post, body = sys.argv[1:7]
enc = dict(encoding="utf-8", errors="surrogateescape", newline="")
text = open(path, **enc).read() if os.path.exists(path) else ""
for arrows in (">>>", "<<<"):       # bloques escritos con el nombre anterior
    text = text.replace(f"{arrows} kalicustom441:{tag} {arrows}", f"{arrows} nexorasys:{tag} {arrows}")
begin = f"{pre} >>> nexorasys:{tag} >>>{post}"
end = f"{pre} <<< nexorasys:{tag} <<<{post}"
block = f"{begin}\n{body}\n{end}\n"
if begin in text and end in text and text.index(begin) < text.index(end):
    head, rest = text.split(begin, 1)
    tail = rest.split(end, 1)[1]
    text = head + block + tail.removeprefix("\n")
elif begin in text or end in text:
    sys.exit("bloque incompleto en " + path)
elif where == "inicio":
    text = block + text
else:
    if text and not text.endswith("\n"):
        text += "\n"
    text += block
sys.stdout.buffer.write(text.encode("utf-8", "surrogateescape"))
PY
}

# ensure_block archivo etiqueta inicio|fin prefijo sufijo contenido
# Mantiene un bloque delimitado dentro de un archivo del usuario. El resto del
# archivo no se toca. prefijo/sufijo son los signos de comentario del formato.
ensure_block() {
    local file="$1" tag="$2" where="$3" pre="$4" post="$5" body="$6" tmp rc=0
    # Un enlace (dotfiles gestionados con stow, por ejemplo) se sigue, no se rompe
    [[ -L "$file" ]] && file=$(readlink -f -- "$file")
    tmp=$(mktemp) || return 1
    _block_render "$file" "$tag" "$where" "$pre" "$post" "$body" > "$tmp" || rc=$?
    if (( rc == 0 )); then
        BLOCK_TAG="$tag"
        install_file "$tmp" "$file" "$(stat -c %a "$file" 2>/dev/null || echo 644)" || rc=$?
        BLOCK_TAG=""
    else
        error "No se pudo preparar el bloque $tag en $file"
    fi
    rm -f -- "$tmp"
    return "$rc"
}

# undo_block archivo etiqueta backup|"" : deja el bloque como estaba en el backup
# (o lo quita) y conserva todo lo demás, incluidas ediciones posteriores.
undo_block() {
    local file="$1" tag="$2" backup="$3" tmp rc=0
    if [[ ! -f "$file" ]]; then
        [[ -n "$backup" ]] || return 0
        mkdir -p -- "$(dirname "$file")" && cp -a -- "$backup" "$file"   # se borró: vuelve entero
        return
    fi
    tmp=$(mktemp) || return 1
    python3 - "$file" "$tag" "$backup" > "$tmp" <<'PY' || rc=$?
import re, sys
path, tag, backup = sys.argv[1:4]
enc = dict(encoding="utf-8", errors="surrogateescape", newline="")
t = re.escape(tag)
rx = re.compile(r"^[^\n]*>>> (?:nexorasys|kalicustom441):%s >>>[^\n]*\n.*?^[^\n]*<<< (?:nexorasys|kalicustom441):%s <<<[^\n]*(?:\n|\Z)" % (t, t), re.S | re.M)
old = rx.search(open(backup, **enc).read()) if backup else None
text = open(path, **enc).read()
if rx.search(text):
    text = rx.sub(lambda m: old.group(0) if old else "", text, count=1)
elif old and old.start() == 0:
    text = old.group(0) + text
elif old:
    text += ("" if not text or text.endswith("\n") else "\n") + old.group(0)
sys.stdout.buffer.write(text.encode("utf-8", "surrogateescape"))
PY
    if (( rc == 0 )); then
        if [[ -z "$backup" && ! -s "$tmp" ]]; then
            rm -f -- "$file"               # el archivo lo creamos nosotros
        elif chmod --reference="$file" "$tmp" && cp -p -- "$tmp" "$file.nexora-undo"; then
            mv -fT -- "$file.nexora-undo" "$file" || rc=1
        else
            rc=1
        fi
    fi
    rm -f -- "$tmp"
    return "$rc"
}

# --- Deshacer -------------------------------------------------------------------

# undo_entry carpeta_backup seq tipo destino dato
undo_entry() {
    local dir="$1" seq="$2" kind="$3" target="$4" data="$5" tmp
    log "UNDO  $kind $target ($data)"
    case "$kind" in
        file)
            _assert_home_path "$target" || return 1
            _mark_clear "$target"
            if [[ "$data" == absent ]]; then rm -rf -- "$target"; return; fi
            [[ -e "$dir/files/$seq" || -L "$dir/files/$seq" ]] || { error "Falta el backup de $target"; return 1; }
            mkdir -p -- "$(dirname "$target")" || return 1
            tmp="$(dirname "$target")/.nexora-undo.$$"
            rm -rf -- "$tmp"
            cp -a -- "$dir/files/$seq" "$tmp" || { rm -rf -- "$tmp"; return 1; }
            rm -rf -- "$target" && mv -T -- "$tmp" "$target" ;;
        block)
            _assert_home_path "${target%|*}" || return 1
            if [[ "$data" == absent ]]; then undo_block "${target%|*}" "${target##*|}" ""; return; fi
            undo_block "${target%|*}" "${target##*|}" "$dir/files/$seq" ;;
        sys)
            _assert_sys_path "$target" || return 1
            if [[ "$data" == absent ]]; then as_root rm -rf -- "$target"; return; fi
            [[ -s "$dir/files/$seq" ]] || { error "Falta el backup de $target"; return 1; }
            as_root rm -rf -- "$target" && as_root tar -C / -xpf - < "$dir/files/$seq" ;;
        xfconf)
            xf_restore "${target%%|*}" "${target#*|}" "$data" ;;
        rmpkg) need_root && undo_remove_package "$target" ;;
        alt)   need_root && undo_alternative "$target" "$data" ;;
        pkg) return 0 ;;   # los paquetes no se quitan al deshacer; ver --remove-packages
        *) error "Tipo de registro desconocido: $kind"; return 1 ;;
    esac
}

# undo_list : lee de stdin líneas  carpeta <TAB> seq <TAB> comp <TAB> tipo <TAB>
# destino <TAB> dato  ya ordenadas (lo más reciente primero).
undo_list() {
    local list comps comp dir seq kind target data rc=0
    list=$(cat)
    [[ -n "$list" ]] || return 0
    comps=$(cut -f3 <<< "$list" | sort -u)
    for comp in $comps; do
        declare -F "mod_${comp//-/_}_before_undo" >/dev/null && { "mod_${comp//-/_}_before_undo" || true; }
    done
    while IFS=$'\t' read -r -u 8 dir seq comp kind target data; do
        undo_entry "$dir" "$seq" "$kind" "$target" "$data" || { rc=1; error "No se pudo deshacer: $target"; }
    done 8<<< "$list"
    for comp in $comps; do
        declare -F "mod_${comp//-/_}_after_undo" >/dev/null && { "mod_${comp//-/_}_after_undo" || true; }
    done
    return "$rc"
}

# Deshace un componente dentro de una ejecución concreta (fallo o interrupción)
rollback_component() {
    local dir="$1" comp="$2" rc=0
    is_dry && return 0
    [[ -f "$dir/manifest.tsv" ]] || return 0
    awk -F'\t' -v OFS='\t' -v c="$comp" -v d="$dir" '$2==c {print d,$1,$2,$3,$4,$5}' "$dir/manifest.tsv" |
        tac | undo_list || rc=1
    if (( rc != 0 )); then
        error "No se pudo deshacer $comp por completo. Sus copias siguen en $dir"
        return 1
    fi
    # Las entradas deshechas pasan a ser inertes sin alterar la numeración
    awk -F'\t' -v OFS='\t' -v c="$comp" '$2==c && $3!="pkg" {$3="pkg"; $4="(deshecho) " $4} {print}' \
        "$dir/manifest.tsv" > "$dir/manifest.new" && mv -f "$dir/manifest.new" "$dir/manifest.tsv"
    if [[ -f "$dir/ledger-before/$comp.tsv" ]]; then
        cp -a "$dir/ledger-before/$comp.tsv" "$LEDGER_DIR/$comp.tsv"
    else
        rm -f "$LEDGER_DIR/$comp.tsv"
    fi
}

# Detecta una ejecución cortada (apagón, kill) y deshace lo que quedó a medias.
recover_interrupted() {
    is_dry && return 0
    local dir comp
    for dir in "$BACKUP_DIR"/*/; do
        dir="${dir%/}"
        [[ -f "$dir/status" && "$(cat "$dir/status")" == running ]] || continue
        warn "La ejecución ${dir##*/} se interrumpió"
        if [[ -s "$dir/current" ]]; then
            comp=$(cat "$dir/current")
            info "Deshaciendo el componente a medias: $comp"
            rollback_component "$dir" "$comp" || return 1
        fi
        rm -f "$dir/current"
        echo "done" > "$dir/status"
    done
}

# Guarda una foto de los destinos indicados (stdin: tipo <TAB> destino) antes de
# deshacer, para no perder ediciones posteriores del usuario.
snapshot_targets() {
    local kind target value prev="$CUR_COMP"
    CUR_COMP="snapshot"
    run_begin snapshot
    while IFS=$'\t' read -r -u 7 kind target; do
        case "$kind" in
            file)  record_file "$target" || return 1 ;;
            block) record_file "${target%|*}" || return 1 ;;
            sys)  record_sys "$target" || return 1 ;;
            xfconf)
                value=$(xf_get_variant "${target%%|*}" "${target#*|}") || value=absent
                _record_seq; _record xfconf "$target" "$value" ;;
        esac
    done 7< <(sort -u)
    [[ -s "$RUN_DIR/manifest.tsv" ]] && info "Estado previo guardado en $RUN_DIR"
    run_end
    CUR_COMP="$prev"
}

list_backups() {
    local dir n
    title "Backups disponibles"
    for dir in "$BACKUP_DIR"/*/; do
        [[ -f "$dir/status" ]] || { info "No hay backups"; return 0; }
        n=$(wc -l < "$dir/manifest.tsv")
        printf '  %-17s %-9s %4s cambios  %s\n' "$(basename "$dir")" "$(cat "$dir/status")" "$n" \
            "$(cut -f2 "$dir/manifest.tsv" | sort -u | paste -sd, -)"
    done
    info "«done» se puede restaurar; «snapshot» es una foto previa a una restauración"
}

# restore_to ID|latest|original : vuelve al estado ANTERIOR a esa ejecución,
# deshaciendo también las posteriores, de la más nueva a la más antigua.
restore_to() {
    local want="$1" dir id runs=() entries rc=0
    for dir in "$BACKUP_DIR"/*/; do
        [[ -f "$dir/status" && "$(cat "$dir/status")" == "done" ]] && runs+=("$(basename "$dir")")
    done
    (( ${#runs[@]} )) || { info "No hay nada que restaurar"; return 0; }
    case "$want" in
        latest)   want="${runs[-1]}" ;;
        original) want="${runs[0]}" ;;
    esac
    [[ " ${runs[*]} " == *" $want "* ]] || { error "No existe un backup restaurable «$want». Usa --list-backups"; return 1; }

    entries=""
    for (( i=${#runs[@]}-1; i>=0; i-- )); do
        id="${runs[i]}"
        [[ "$id" < "$want" ]] && break
        entries+=$(tac "$BACKUP_DIR/$id/manifest.tsv" |
            awk -F'\t' -v OFS='\t' -v d="$BACKUP_DIR/$id" '{print d,$1,$2,$3,$4,$5}')$'\n'
    done
    entries=$(sed '/^$/d' <<< "$entries")

    title "Restaurar al estado anterior a $want"
    awk -F'\t' '$4!="pkg" {print "  - " $5}' <<< "$entries" | sort -u | head -n 60
    if is_dry; then sim "se restaurarían los elementos anteriores"; return 0; fi
    confirm "¿Restaurar estos elementos?" || { info "Cancelado"; return 1; }
    if awk -F'\t' '$4~/^(sys|alt|rmpkg)$/ {f=1} END {exit !f}' <<< "$entries"; then need_root || return 1; fi
    if awk -F'\t' '$4=="xfconf" {f=1} END {exit !f}' <<< "$entries" && ! have_xfconf; then
        error "xfconf no responde. Inicia sesión en XFCE (o en una TTY con tu usuario) y repite"
        return 1
    fi

    awk -F'\t' -v OFS='\t' '$4!="pkg" {print $4,$5}' <<< "$entries" | snapshot_targets || return 1
    undo_list <<< "$entries" || rc=1
    if (( rc != 0 )); then
        error "Restauración incompleta: puedes repetir el mismo comando"
        return 1
    fi
    rm -rf "$LEDGER_DIR"
    cp -a "$BACKUP_DIR/$want/ledger-before" "$LEDGER_DIR"
    for id in "${runs[@]}"; do
        [[ "$id" < "$want" ]] || echo undone > "$BACKUP_DIR/$id/status"
    done
    ok "Restauración completada"
}

is_installed() { [[ -f "$LEDGER_DIR/$1.tsv" ]]; }

# uninstall_component nombre : devuelve cada destino a su original
uninstall_component() {
    local comp="$1" ledger="$LEDGER_DIR/$1.tsv" entries rc=0
    is_installed "$comp" || { info "$comp no está instalado"; return 0; }
    entries=$(tac "$ledger" | awk -F'\t' -v OFS='\t' -v b="$BACKUP_DIR" -v c="$comp" '{print b "/" $2,$1,c,$3,$4,$5}')
    title "Desinstalar $comp"
    if is_dry; then
        awk -F'\t' '$4!="pkg" {print $5}' <<< "$entries" | while IFS= read -r t; do sim "restaurar $t"; done
        return 0
    fi
    if awk -F'\t' '$4~/^(sys|alt|rmpkg)$/ {f=1} END {exit !f}' <<< "$entries"; then need_root || return 1; fi
    if awk -F'\t' '$4=="xfconf" {f=1} END {exit !f}' <<< "$entries" && ! have_xfconf; then
        error "xfconf no responde; no se puede desinstalar $comp ahora"; return 1
    fi
    # La desinstalación es una ejecución más: también se puede restaurar
    RUN_DIR=""; run_begin running
    echo "$comp" > "$RUN_DIR/current"
    local kind target value
    CUR_COMP="$comp"
    while IFS=$'\t' read -r -u 7 kind target; do
        case "$kind" in
            file)  record_file "$target" || rc=1 ;;
            block) record_file "${target%|*}" "${target##*|}" || rc=1 ;;
            sys)  record_sys "$target" || rc=1 ;;
            xfconf) value=$(xf_get_variant "${target%%|*}" "${target#*|}") || value=absent
                    _record_seq; _record xfconf "$target" "$value" ;;
            alt) if value=$(alternative_state "$target"); then _record_seq; _record alt "$target" "$value"; fi ;;
            rmpkg) ;;   # restaurar una desinstalación no vuelve a quitar programas
        esac
    done 7< <(awk -F'\t' -v OFS='\t' '$4!="pkg" {print $4,$5}' <<< "$entries")
    (( rc == 0 )) || { error "No se pudo guardar el estado actual; no se desinstala $comp"; run_end; CUR_COMP=main; return 1; }
    undo_list <<< "$entries" || rc=1
    if (( rc == 0 )); then
        rm -f "$ledger"
        ok "$comp desinstalado; se recuperó el estado original"
    else
        error "$comp se desinstaló solo en parte; repite el comando"
    fi
    run_end
    CUR_COMP="main"
    return "$rc"
}

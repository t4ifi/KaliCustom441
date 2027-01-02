# shellcheck shell=bash
# ==============================================================================
# lib/migrate.sh - Paso de KaliCustom441 (nombre anterior) a NexoraSys
#
# Cambia de nombre lo instalado y las rutas del registro de backups, de modo que
# desinstalar y restaurar sigan funcionando. Solo se hace al instalar. Mientras
# tanto, --restore y --uninstall trabajan con la carpeta antigua tal cual.
# La carpeta de estado se mueve al final: si algo se corta, al repetir continúa.
# ==============================================================================

OLD_STATE="${XDG_STATE_HOME:-$HOME/.local/state}/kalicustom441"
OLD_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/kalicustom441"
OLD_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/kalicustom441"
OLD_DATA="${XDG_DATA_HOME:-$HOME/.local/share}/kalicustom441"

use_state_dir() {
    STATE_DIR="$1"; LEDGER_DIR="$1/ledger"; BACKUP_DIR="$1/backups"
}

# Sin migrar todavía: se usa la carpeta antigua
NEW_STATE="$STATE_DIR"
if [[ -d "$OLD_STATE" && ! -d "$NEW_STATE" ]]; then use_state_dir "$OLD_STATE"; fi
needs_migration() { [[ "$STATE_DIR" == "$OLD_STATE" ]]; }

# own_bin nombre : ruta del programa, con el nombre nuevo o el anterior
own_bin() {
    local b="$HOME/.local/bin"
    if [[ ! -x "$b/nexora-$1" && -x "$b/kc441-$1" ]]; then echo "$b/kc441-$1"; else echo "$b/nexora-$1"; fi
}

_migrate_xfconf() {
    local ch prop old new
    while read -r ch prop; do
        old=$(xf_get_variant "$ch" "$prop") || continue
        new="${old//"$OLD_DATA/"/"$NX_DATA/"}"; new="${new//kc441-/nexora-}"
        [[ "$old" == "$new" ]] && continue
        _xf_call SetProperty "$ch" "$prop" "$new" >/dev/null || return 1
        log "MIGRA xfconf $ch $prop = $new"
    done < <(
        printf 'xfce4-panel /plugins/plugin-%s\n' 44101/items 44108/button-icon \
            44115/command 44116/command 44117/command
        LC_ALL=C.UTF-8 xfconf-query -c xfce4-keyboard-shortcuts -lv 2>/dev/null |
            awk '/kc441-/ {print "xfce4-keyboard-shortcuts", $1}')
}

migrate_old_name() {
    local stopped=0 rc=0
    needs_migration || return 0
    title "Cambio de nombre: KaliCustom441 pasa a ser NexoraSys"
    if is_dry; then sim "renombrar lo instalado con el nombre anterior, sin perder backups"; return 0; fi
    if grep -qs $'\txfconf\t' "$LEDGER_DIR"/*.tsv && ! have_xfconf; then
        error "xfconf no responde. Ejecuta el instalador desde una terminal dentro de XFCE"; return 1
    fi
    # El panel reescribe su configuración al cerrarse: se cierra antes
    if in_xfce_session && pgrep -u "$UID" -x xfce4-panel >/dev/null; then
        panel_stop || return 1
        stopped=1
    fi
    _migrate_files && { ! have_xfconf || _migrate_xfconf; } &&
        { [[ ! -d "$OLD_CACHE" || -e "$CACHE_DIR" ]] || mv -T -- "$OLD_CACHE" "$CACHE_DIR"; } &&
        mv -T -- "$OLD_STATE" "$NEW_STATE" || rc=1
    if (( rc == 0 )); then
        LOG_FILE="${LOG_FILE/#"$OLD_STATE"/"$NEW_STATE"}"
        use_state_dir "$NEW_STATE"
        if has fc-cache; then fc-cache -f "$HOME/.local/share/fonts" >> "$LOG_FILE" 2>&1 || true; fi
        ok "Instalación anterior actualizada al nuevo nombre"
    else
        error "No se pudo completar el cambio de nombre. Repite ./install.sh para continuar"
    fi
    if (( stopped )); then panel_start || true; fi
    return "$rc"
}

_migrate_files() {
    python3 - "$HOME" "$OLD_STATE" "$NEW_STATE" "$OLD_CONFIG" "$NX_CONFIG" "$OLD_DATA" "$NX_DATA" "$ROOT_DIR" \
        >> "$LOG_FILE" 2>&1 <<'PY'
import glob, hashlib, os, re, shutil, subprocess, sys
home, old_state, new_state, old_conf, new_conf, old_data, new_data, repo = sys.argv[1:9]
enc = dict(encoding="utf-8", errors="surrogateescape", newline="")
conf = os.path.dirname(old_conf)

def rename(s):
    """Solo nombres que puso el proyecto: una carpeta «KaliCustom441» del usuario no cambia."""
    for a, b in ((old_conf, new_conf), (old_data, new_data), (old_state, new_state)):
        s = re.sub(re.escape(a) + r"(?=[/\"'\s|]|$)", lambda m: b, s)
    s = re.sub(r"((?:\.config|\.cache|/share|/state)\}?/)kalicustom441\b", r"\1nexorasys", s)
    s = re.sub(r"((?:gtk-3\.0|kitty)/|include |url\(\")kalicustom441\.(css|conf)\b", r"\1nexorasys.\2", s)
    s = re.sub(r"(/fonts/)KaliCustom441(?=-Hack|-panel|/|$)", r"\1NexoraSys", s)
    s = re.sub(r"(>>>|<<<) kalicustom441:", r"\1 nexorasys:", s)
    return re.sub(r"\bkc441-", "nexora-", s)

def rewrite(path):
    path = os.path.realpath(path)
    if not os.path.isfile(path) or os.path.getsize(path) > 2_000_000:
        return
    data = open(path, "rb").read()
    if b"\0" in data or (b"kalicustom441" not in data.lower() and b"kc441-" not in data):
        return
    new = rename(data.decode("utf-8", "surrogateescape")).encode("utf-8", "surrogateescape")
    if new != data:
        tmp = path + ".nexora-tmp"
        with open(tmp, "wb") as f:
            f.write(new)
        shutil.copystat(path, tmp)
        os.replace(tmp, path)
        print("MIGRA contenido", path)

def rewrite_any(path, target):
    if os.path.isfile(path):
        rewrite(path)
    elif os.path.isdir(path) and re.search(r"/eww$|/genmon$", target):   # carpetas con guiones propios
        for base, _, names in os.walk(path):
            for n in names:
                if not os.path.islink(os.path.join(base, n)):
                    rewrite(os.path.join(base, n))

def mark(path):
    return os.path.join(old_state, "marks", hashlib.sha256(os.fsencode(path)).hexdigest()[:32])

def signature(path):
    if os.path.isfile(path):
        return hashlib.sha256(open(path, "rb").read()).hexdigest()
    cmd = ("cd -- \"$1\" && find . \\( -type f -o -type l \\) ! -name icon-theme.cache "
           "-printf '%P\\t%s\\t%l\\n' | LC_ALL=C sort | sha256sum | cut -d' ' -f1")
    return subprocess.run(["bash", "-c", cmd, "_", path], check=True, capture_output=True, text=True).stdout.strip()

# 1. Qué archivos gestiona el proyecto, según sus registros
tables = glob.glob(glob.escape(old_state) + "/ledger/*.tsv")
runs = [d for d in glob.glob(glob.escape(old_state) + "/backups/*") if os.path.isdir(d)]
tables += [t for d in runs for t in glob.glob(glob.escape(d) + "/ledger-before/*.tsv")]
manifests = [d + "/manifest.tsv" for d in runs if os.path.isfile(d + "/manifest.tsv")]
def rows(path):
    return [line.split("\t", 4) for line in open(path, **enc).read().split("\n") if line.count("\t") >= 4]
targets = set()
for t in tables + manifests:
    for r in rows(t):
        if r[2] in ("file", "block"):
            targets.add(r[3].rsplit("|", 1)[0] if r[2] == "block" else r[3])

# 2. Los archivos editados por el usuario siguen contando como editados, aunque
#    el original del repositorio haya cambiado por el nombre
for live, src in ((conf + "/picom/picom.conf", "Components/picom-config/picom.conf"),
                  (conf + "/eww", "Components/eww"),
                  (old_conf + "/zshrc.zsh", "templates/zsh/nexorasys.zsh")):
    m = mark(live)
    if os.path.exists(live) and os.path.exists(m) and open(m).read().strip() != signature(live):
        open(m, "w").write(signature(os.path.join(repo, src)) + "\n")
        print("MIGRA conserva la edición de", live)

# 3. Mover. «.off» son los archivos que aparta el modo seguro
moves = [(old_conf, new_conf), (old_data, new_data)]
for t in sorted(targets):
    for suffix in ("", ".off"):
        if rename(t) != t and not t.startswith((old_conf + "/", old_data + "/")):
            moves.append((t + suffix, rename(t) + suffix))
for a, b in moves:
    if os.path.lexists(a):
        if os.path.lexists(b):
            print("MIGRA ya existe, se deja el antiguo:", a)
            continue
        os.makedirs(os.path.dirname(b), exist_ok=True)
        os.rename(a, b)
        print("MIGRA", a, "->", b)
for t in targets:
    if rename(t) != t and os.path.exists(mark(t)):
        os.replace(mark(t), mark(rename(t)))

# 4. Contenido: bloques, rutas y accesos directos
for t in sorted(targets):
    for suffix in ("", ".off"):
        rewrite_any(rename(t) + suffix, t)

# 5. Copias de seguridad y registros. «sys» (archivos de root) no cambia aquí
for d in runs:
    for r in rows(d + "/manifest.tsv") if os.path.isfile(d + "/manifest.tsv") else []:
        if r[2] in ("file", "block") and r[4] == "copy":
            f = os.path.join(d, "files", r[0])
            if not os.path.islink(f):
                rewrite_any(f, r[3])
for t in tables + manifests:
    out = []
    for line in open(t, **enc).read().split("\n"):
        r = line.split("\t", 4)
        if len(r) == 5 and r[2] in ("file", "block", "xfconf"):
            line = "\t".join(r[:3] + [rename(r[3]), rename(r[4])])
        out.append(line)
    with open(t + ".nexora-tmp", "w", **enc) as f:
        f.write("\n".join(out))
    os.replace(t + ".nexora-tmp", t)
PY
}

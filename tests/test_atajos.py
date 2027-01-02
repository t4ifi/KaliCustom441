"""Prueba la lógica del editor de atajos con un xfconf simulado (sin interfaz)."""
import importlib.machinery
import importlib.util
import pathlib
import sys

sys.dont_write_bytecode = True
path = pathlib.Path(__file__).resolve().parent.parent / "scripts" / "nexora-atajos"
loader = importlib.machinery.SourceFileLoader("atajos", str(path))
a = importlib.util.module_from_spec(importlib.util.spec_from_loader("atajos", loader))
loader.exec_module(a)

C, W = "/commands/custom/", "/xfwm4/custom/"


class FakeXfconf:
    def __init__(self, data):
        self.data, self.fail_on = dict(data), None

    def __call__(self, *args):
        if args[0] == "-lv":
            return 0, "\n".join(f"{k:<45} {v}" for k, v in self.data.items())
        if self.fail_on and "-s" in args and args[1] == self.fail_on:
            return 1, ""
        if "-r" in args:
            self.data.pop(args[1], None)
        else:
            self.data[args[1]] = args[args.index("-s") + 1]
        return 0, ""


def new():
    fake = FakeXfconf({
        C + "override": "true", "/commands/default/<Super>z": "no",
        C + "<Super>Return": "kitty", C + "<Super>space": a.BIN + "nexora-atajos",
        C + "<Primary><Alt>t": "exo-open --launch TerminalEmulator",
        W + "<Super>q": "close_window_key", W + "<Alt><Shift>Tab": "cycle_reverse_windows_key",
        W + "<Super>1": "workspace_1_key", W + "Left": "left_key", W + "override": "true"})
    store = a.Store(fake)
    store.load()
    return fake, store


def find(store, action):
    return next(s for s in store.shortcuts() if s.action == action)


fake, store = new()
assert C + "override" not in store.values and not any("default" in p for p in store.values)
assert "left_key" not in [s.action for s in store.shortcuts()]
assert find(store, "workspace_1_key").name == "Ir al escritorio 1"
assert find(store, "maximize_window_key").accel is None                 # del catálogo, sin atajo

# Mover, deshacer
undo = store.apply(store.plan(find(store, "kitty"), "<Super>t"))
assert fake.data[C + "<Super>t"] == "kitty" and C + "<Super>Return" not in fake.data
store.apply(undo)
assert fake.data[C + "<Super>Return"] == "kitty" and C + "<Super>t" not in fake.data

# Conflicto entre grupos, aunque los modificadores estén en otro orden
assert store.owners("<Shift><Alt>Tab")[0].action == "cycle_reverse_windows_key"
before = dict(fake.data)
undo = store.apply(store.plan(find(store, "kitty"), "<Super>q"))
assert fake.data[C + "<Super>q"] == "kitty" and W + "<Super>q" not in fake.data
store.apply(undo)
assert fake.data == before

# Quitar y crear
undo = store.apply(store.plan(find(store, "kitty"), None))
assert "kitty" not in fake.data.values() and find(store, "kitty").accel is None
store.apply(undo)
store.apply(store.plan(a.Shortcut("commands", "wireshark"), "<Super>w"))
assert fake.data[C + "<Super>w"] == "wireshark"

# Si falla al escribir, todo queda como estaba
fake, store = new()
before = dict(fake.data)
fake.fail_on = C + "<Super>q"
try:
    store.apply(store.plan(find(store, "kitty"), "<Super>q"))
    raise SystemExit("debía fallar")
except a.StoreError:
    pass
assert fake.data == before

# Combinaciones
assert a.check_accel("s")[0] and a.check_accel("<Shift>l")[0]           # el fallo del instalador antiguo
assert a.check_accel("<Primary><Alt>F3")[0]
assert a.check_accel("<Primary>c") == (None, "Ctrl + C se usa dentro de muchos programas")
for good in ("<Super>s", "F5", "Print", "<Shift>Print", "XF86AudioMute", "<Primary><Alt>t"):
    assert a.check_accel(good) == (None, None), good
assert a.build_accel({"super", "shift"}, "S") == "<Shift><Super>s"
assert a.accel_text("<Super>Return") == "Win + Enter"
assert a.accel_text("<Primary>slash") == "Ctrl + /"

# XFCE sin atajos propios todavía
try:
    a.Store(FakeXfconf({C + "x": "y"})).load()
    raise SystemExit("debía avisar")
except a.StoreError:
    pass
print("  editor de atajos: correcto")

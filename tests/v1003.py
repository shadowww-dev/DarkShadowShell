#!/usr/bin/env python3
"""V10.03: the list of keys on every window manager, a variant for its own layout, where the sound goes, the bar style Pills"""
import ast
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import types

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
H = tempfile.mkdtemp(prefix="v1003-")
R = H + "/.config/rice"
os.makedirs(R)
os.makedirs(H + "/fake")
WMS = ("HYPRLAND_INSTANCE_SIGNATURE", "NIRI_SOCKET", "MANGO_INSTANCE_SIGNATURE", "SWAYSOCK", "XDG_CURRENT_DESKTOP")
BASE = {k: v for k, v in os.environ.items() if k not in WMS}
BASE.update(HOME=H, PYTHONDONTWRITEBYTECODE="1", PATH=H + "/fake:" + os.environ["PATH"])
os.environ["HOME"] = H
bad = 0


def ok(c, what, *more):
    global bad
    print(("ok  " if c else "BAD ") + what, *([] if c else more))
    bad += not c


def run(tool, *a, **env):
    return subprocess.run([sys.executable, str(ROOT / "bin" / tool), *a], env={**BASE, **env}, capture_output=True, text=True, timeout=30)


# ---- the keys
for wm, env in (("none", {}), ("Hyprland", {"HYPRLAND_INSTANCE_SIGNATURE": "x"}), ("niri", {"NIRI_SOCKET": "/x"}), ("MangoWM", {"MANGO_INSTANCE_SIGNATURE": "x"}), ("sway", {"SWAYSOCK": "/x"}), ("DriftWM", {"XDG_CURRENT_DESKTOP": "driftwm"})):
    r = run("rice-keymap", "list", **env)
    try:
        ok(json.loads(r.stdout)["keys"]["launcher"]["now"] != "", "the list of keys: " + wm)
    except Exception:
        ok(False, "the list of keys: " + wm, r.stderr[-300:])
run("rice-keymap", "set", "launcher", "SUPER + T")
k = json.loads(run("rice-keymap", "list").stdout)["keys"]
ok(k["launcher"]["now"] == "SUPER + T" and k["stack"]["now"] == "OFF", "a key that is taken over")
# the slip that broke it: a name of a function used for something else inside of another one, which calls it
slips = []
for f in sorted((ROOT / "bin").iterdir()):
    if not f.is_file() or b"python3" not in f.read_bytes()[:40]:
        continue
    m = ast.parse(f.read_text())
    top = {n.name for n in m.body if isinstance(n, ast.FunctionDef)}
    for fn in (n for n in ast.walk(m) if isinstance(n, ast.FunctionDef)):
        own, todo = [], list(fn.body)
        while todo:
            n = todo.pop()
            own.append(n)
            if not isinstance(n, (ast.FunctionDef, ast.Lambda, ast.ListComp, ast.SetComp, ast.DictComp, ast.GeneratorExp)):
                todo += list(ast.iter_child_nodes(n))
        sets = {}
        for n in own:
            if isinstance(n, ast.Name) and isinstance(n.ctx, ast.Store):
                sets[n.id] = min(n.lineno, sets.get(n.id, 1 << 30))
        free = {x for n in own if isinstance(n, (ast.Global, ast.Nonlocal)) for x in n.names} | {a.arg for a in fn.args.args}
        slips += ["%s:%d %s" % (f.name, n.lineno, n.func.id) for n in own if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id in top and n.func.id not in free and sets.get(n.func.id, 0) >= n.lineno]
ok(not slips, "no function is hidden by a name of its own", slips)
# ---- the layouts
src = (ROOT / "bin/hypr-set").read_text().rstrip().rsplit("\n", 1)[0]      # (without its last line, which runs it)
hs = types.ModuleType("hs")
exec(compile(src, "hypr-set", "exec"), hs.__dict__)
LIST = {"ro": ["std", "winkeys"], "us": ["intl", "dvorak"], "pl": ["dvorak"]}
hs.xkb_variants = lambda lay: [(v, v) for v in LIST.get(lay, [])]
hs.xkb_variants_all = lambda: [k for k, v in LIST.items() for _ in v]
for lay, var, want in (("us,ro", ",std", ",std"), ("us,ro", "std", ",std"), ("ro,us", "std,", "std,"), ("us,ro,pl", "std,dvorak", "dvorak,std,"), ("us", "std", ""), ("us", "intl", "intl"), ("us,ro", "", ""), ("us,ro", "nope", ""), ("us,ro", "std,std", ",std")):
    got = hs.kbd_fit(lay, var)
    ok(got == want, "variants %s / %s" % (lay, var), repr(got))
json.dump({"kbd": {"layouts": "us,ro", "variants": ",std"}}, open(R + "/hypr.json", "w"))
ok(hs.load()["kbd"]["variants"] == ",std", "read and written again it stays with its layout")
# ---- the sound
fake = {"pw-dump": "cat <<'J'\n" + json.dumps([
    {"id": 40, "type": "PipeWire:Interface:Node", "info": {"props": {"node.name": "airpods", "media.class": "Audio/Sink"}}},
    {"id": 60, "type": "PipeWire:Interface:Node", "info": {"props": {"node.name": "Firefox", "media.class": "Stream/Output/Audio"}}},
    {"id": 61, "type": "PipeWire:Interface:Node", "info": {"props": {"node.name": "rice_eq_out", "media.class": "Stream/Output/Audio"}}},
    {"id": 62, "type": "PipeWire:Interface:Node", "info": {"props": {"node.name": "Discord", "media.class": "Stream/Input/Audio"}}},
    {"id": 9, "type": "PipeWire:Interface:Metadata", "props": {"metadata.name": "default"}, "metadata": [{"subject": s, "key": "target.object", "value": "speakers"} for s in (60, 61, 62)]}]) + "\nJ",
    "wpctl": 'echo "wpctl $*" >> "$HOME/said"', "pw-metadata": 'echo "meta $*" >> "$HOME/said"'}
for n, t in fake.items():
    open(H + "/fake/" + n, "w").write("#!/bin/sh\n" + t + "\n")
    os.chmod(H + "/fake/" + n, 0o755)
r = run("rice-sound", "output", "40")
ok(r.returncode == 0 and open(H + "/said").read().splitlines() == ["wpctl set-default 40", "meta -d 60 target.object"], "the output, and the app that was tied to another one", r.stderr)
# ---- the bar
run("rice-bar", "set", "style", "pills")
ok(json.loads(run("rice-bar", "state").stdout)["style"] == "pills", "Pills are a style again")
sys.exit(bad > 0)

#!/usr/bin/env python3
"""Settings > Motion: the pictures play the numbers Hyprland gets (bin/hypr-set and quickshell/rice-settings/motion.js),
and every line of every style is one Hyprland takes."""
import json, os, re, sys

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
src = open("bin/hypr-set").read()
g = {"__name__": "hypr-set"}
exec(compile(src[:src.rindex("\nmain(")], "bin/hypr-set", "exec"), g)
n = bad = 0


def ok(what, good):
    global n, bad
    n += 1
    bad += not good
    print(("ok %d - " if good else "not ok %d - ") % n + what)


def data():
    return {"springs": g["SPRINGS"], "beziers": g["BEZIERS"], "styles": g["MOTION"]}


want = json.loads(json.dumps(data()))
JS = "quickshell/rice-settings/motion.js"
js = open(JS).read()
line = re.search(r"^const DATA = (.*)$", js, re.M)
if "--write" in sys.argv:          # after a change in hypr-set: python3 tests/motion.py --write
    open(JS, "w").write(js[:line.start(1)] + json.dumps(want, separators=(",", ":")) + js[line.end(1):])
    sys.exit(0)
ok("the pictures in Settings have the numbers of hypr-set", json.loads(line.group(1)) == want)

# the animation tree and the styles of Hyprland 0.55 to 0.57 (src/animation/AnimationManager.cpp)
TREE = set("windows windowsIn windowsOut windowsMove layers layersIn layersOut fade fadeIn fadeOut fadeLayersIn fadeLayersOut "
           "workspaces specialWorkspace".split())
WIN = re.compile(r"slide( (top|bottom|left|right))?|gnomed|popin \d+%")
WS = re.compile(r"slide|slidevert|fade|slidefade(vert)? \d+%")
LAY = re.compile(r"fade|slide|popin \d+%")
for name in g["MOTION"]:
    good, curves = True, set()
    for pct in (50, 100, 200):
        for ln in g["anim_lines"](pct, name):
            c = re.fullmatch(r'hl\.curve\("([\w-]+)", \{ type = "(spring|bezier)", (.*) \}\)', ln)
            if c:
                curves.add((c[2], c[1]))
                if c[2] == "spring":
                    m, k, d = [float(x) for x in re.findall(r"= ([\d.]+)", c[3])]
                    good &= m > 0 and k > 0 and d > 0.5
                continue
            a = re.fullmatch(r'hl\.animation\(\{ leaf = "(\w+)", enabled = true, speed = ([\d.]+), (spring|bezier) = "([\w-]+)"(?:, style = "([^"]+)")? \}\)', ln)
            if not a:
                good = False; print("#", ln); continue
            leaf, sp, kind, curve, st = a.groups()
            fine = leaf in TREE and 0 < float(sp) <= 100 and (kind, curve) in curves
            if st:
                fine &= bool((WIN if leaf.startswith("window") else WS if "orkspace" in leaf else LAY if leaf.startswith("layers") else re.compile("$^")).fullmatch(st))
            if not fine:
                good = False; print("#", ln)
    ok("Hyprland takes every line of " + name, good)
ok("old styles lead to one that exists", all(v in g["MOTION"] for v in g["OLD_STYLES"].values()) and not set(g["OLD_STYLES"]) & set(g["MOTION"]))
nsrc = open("bin/rice-niri").read()
nm = {}
exec(nsrc[nsrc.index("MOTION = {"):nsrc.index("def easing(f, kind")], nm)
ok("niri has the same styles", list(nm["MOTION"]) == list(g["MOTION"]) and nm["OLD_STYLES"] == g["OLD_STYLES"])
lua = open("config/hypr/hyprland.lua").read()
ok("the shipped hyprland.lua starts with " + g["DEF_STYLE"], all(x in lua for x in g["anim_lines"](100, g["DEF_STYLE"]) if x.startswith("hl.animation")))
sys.exit(1 if bad else 0)

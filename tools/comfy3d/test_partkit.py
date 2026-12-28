"""Break a small prop in each way the audit should catch, and check that it says so.

    blender -b --factory-startup --python tools/comfy3d/test_partkit.py -- <any mats dir with oak and leather>
"""

import sys
from pathlib import Path

import bmesh

sys.path.insert(0, str(Path(__file__).parent))
from partkit import Kit

MATS = sys.argv[sys.argv.index("--") + 1]


def good():
    k = Kit("t", MATS)
    k.box("base", (0.4, 0.4, 0.1), (0, 0, 0.05), "oak")
    k.box("post", (0.05, 0.05, 0.3), (0, 0, 0.245), "oak")
    k.sweep("strap", [(0.0, 0.02, 0.35), (0.1, 0.02, 0.30), (0.15, 0.02, 0.099)], "leather", size=(0.03, 0.006), samples=8)
    return k


def hole(k):
    bm = bmesh.new()
    bm.from_mesh(k.parts[1].data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[0]], context="FACES_ONLY")
    bm.to_mesh(k.parts[1].data)


CASES = {
    "good prop": (lambda k: None, None),
    "missing face": (hole, "hole: post"),
    "part in the air": (lambda k: k.box("bolt", (0.02,) * 3, (0.3, 0, 0.5), "oak"), "floating: bolt"),
    "strap to nothing": (lambda k: k.sweep("hose", [(0, 0, 0.3), (0.2, 0, 0.4)], "leather", radius=0.01), "leads nowhere: the end of hose"),
    "two tops level": (lambda k: k.box("inlay", (0.1, 0.1, 0.05), (0.12, -0.1, 0.075), "oak"), "faces share a plane: base and inlay"),
    "over budget": (lambda k: None, "triangles, budget"),
}
bad = 0
for name, (spoil, want) in CASES.items():
    k = good()
    spoil(k)
    fails = k.audit(10 if name == "over budget" else 5000)["fails"]
    ok = not fails if want is None else len(fails) == 1 and want in fails[0]
    bad += not ok
    print("PASS" if ok else "MISS", name, fails)
sys.exit(1 if bad else 0)

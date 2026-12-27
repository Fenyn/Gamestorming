"""Aveline for the title screen, cut from flat planes and painted as the old chapel round her is. The save point keeps its own model
(tools/art/build_save_point.py).

    blender -b --factory-startup --python tools/art/title/build_title_statue.py -- <work folder>
    Godot --headless --path . -s tools/art/title/save_title_statue.gd -- <work folder>

The first writes statue.json and statue.png, the second turns them into the game's mesh and texture.
"""
import json
import sys
from pathlib import Path

import numpy as np
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).parent))
import statue_paint  # noqa: E402
import statue_shapes  # noqa: E402
from statue_look import LOOK  # noqa: E402

OUT = Path(sys.argv[sys.argv.index("--") + 1])


def main():
    tris, parts = [], []
    for name, block in statue_shapes.build(LOOK):
        good = [t for t in block.tris if (t[1] - t[0]).cross(t[2] - t[0]).length > 1e-8]
        tris += good
        parts += [name] * len(good)
        print(f"[statue] {name}: {len(good)}")
    at = np.array([[p[:] for p in t] for t in tris])
    out = np.cross(at[:, 1] - at[:, 0], at[:, 2] - at[:, 0])
    out /= np.linalg.norm(out, axis=1, keepdims=True)
    # Each plane is flat, so its three corners share its own normal.
    bend = np.repeat(out[:, None, :], 3, axis=1)
    tree = BVHTree.FromPolygons([tuple(p) for p in at.reshape(-1, 3).tolist()], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(len(at))])
    uv, size = statue_paint.paint(at, out, parts, tree, OUT / "statue.png", LOOK)
    json.dump({"at": np.round(at, 5).reshape(-1).tolist(), "normal": np.round(bend, 4).reshape(-1).tolist(), "uv": np.round(uv, 6).reshape(-1).tolist()}, open(OUT / "statue.json", "w"))
    print("[statue] triangles", len(at), "texture", size)


main()

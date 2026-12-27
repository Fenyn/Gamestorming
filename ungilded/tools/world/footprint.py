"""Colliders cut to what a model takes up on the floor. tools/world/footprints.gd measures the outlines; this turns them into nodes.
A script that writes a map calls measure() once with every model it stands on the ground, then body() for the lot."""
import json
import math
import os
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GODOT = os.environ.get("GODOT_BIN", r"G:\Godot\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe")
# Metres a collider stands up. The party's body starts 0.3 m over the floor.
TALL = 1.2


def measure(models):
    """res:// path of a model -> the corners (x, z) of its outline, or an empty list for one that lies flat or hangs."""
    with tempfile.TemporaryDirectory() as folder:
        out = Path(folder) / "outlines.json"
        subprocess.run([GODOT, "--headless", "--path", str(ROOT), "-s", "res://tools/world/footprints.gd", "--", str(out), *models], check=True, capture_output=True, timeout=110)
        return json.loads(out.read_text(encoding="utf-8"))


def wide(outline):
    """The longer side of an outline's box."""
    return max(max(p[k] for p in outline) - min(p[k] for p in outline) for k in (0, 1)) if outline else 0


def box(x0, z0, x1, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def turned(outline, x, z, degrees, scale=1.0):
    c, s = math.cos(math.radians(degrees)) * scale, math.sin(math.radians(degrees)) * scale
    return [(x + c * px + s * pz, z - s * px + c * pz) for px, pz in outline]


def body(outlines, name="Solids", parent=".", y=0.0):
    """(sub resources, nodes) of one static body with a shape for each outline, all given in the parent's metres. The group tells the field that
    nobody may be put down there."""
    shapes, nodes = [], ['[node name="%s" type="StaticBody3D" parent="%s" groups=["furniture"]]\ncollision_mask = 0\n' % (name, parent)]
    under = name if parent == "." else "%s/%s" % (parent, name)
    for i, outline in enumerate(outlines):
        points = ", ".join("%.4g, %g, %.4g" % (x, up, z) for up in (y, y + TALL) for x, z in outline)
        shapes.append('[sub_resource type="ConvexPolygonShape3D" id="%s%d"]\npoints = PackedVector3Array(%s)\n' % (name.lower(), i, points))
        nodes.append('[node name="Shape%d" type="CollisionShape3D" parent="%s"]\nshape = SubResource("%s%d")\n' % (i, under, name.lower(), i))
    return shapes, nodes

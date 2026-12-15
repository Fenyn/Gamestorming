"""Pass/fail gates for a game mesh against its TRELLIS source.

    blender -b --factory-startup --python tools/comfy3d/gates.py -- source.glb game.glb out.json [--tris 20000]

Both meshes are aligned by bounding box (the game mesh was rescaled and grounded),
then measured:
  closed       one shell, no open or non-manifold edges after welding UV-seam splits
  budget       triangles <= --tris
  shape        p95 / max surface distance both ways, as a fraction of height
  silhouette   front orthographic IoU
  texture      mean colour difference and speck pixels (diff > 60/255) in the front view
  rig          (skinned meshes) unweighted vertices and max influences per vertex
"""

import argparse
import json
import math
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index("--") + 1:]
ap = argparse.ArgumentParser()
ap.add_argument("source")
ap.add_argument("game")
ap.add_argument("out")
ap.add_argument("--tris", type=int, default=20000)
a = ap.parse_args(argv)

LIMITS = {"shape_p95": 0.005, "shape_max": 0.03, "silhouette_iou": 0.97,
          "texture_mean": 8.0, "texture_specks": 0.0003}  # 0.00076 was visible on the Warmaiden's arms


def load(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    return new, meshes


def bounds(objs):
    lo = Vector((1e9,) * 3)
    hi = Vector((-1e9,) * 3)
    for o in objs:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    return lo, hi


def world_bm(objs, weld):
    bm = bmesh.new()
    for o in objs:
        tmp = bmesh.new()
        tmp.from_mesh(o.data)
        tmp.transform(o.matrix_world)
        me = bpy.data.meshes.new("tmp")
        tmp.to_mesh(me)
        tmp.free()
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    if weld:
        lo, hi = bounds(objs)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5 * (hi - lo).length)
    return bm


bpy.ops.wm.read_factory_settings(use_empty=True)
src_all, src = load(a.source)
game_all, game = load(a.game)

# Align source onto game by bounding box (uniform scale on height, then centre/ground).
slo, shi = bounds(src)
glo, ghi = bounds(game)
s = (ghi.z - glo.z) / (shi.z - slo.z)
root = bpy.data.objects.new("align", None)
bpy.context.scene.collection.objects.link(root)
for o in src_all:
    if o.parent is None:
        o.parent = root
root.scale = (s, s, s)
bpy.context.view_layer.update()
slo, shi = bounds(src)
root.location = Vector(((glo.x + ghi.x) / 2 - (slo.x + shi.x) / 2,
                        (glo.y + ghi.y) / 2 - (slo.y + shi.y) / 2,
                        glo.z - slo.z))
bpy.context.view_layer.update()
H = ghi.z - glo.z
report = {}

gbm = world_bm(game, weld=True)
open_edges = sum(1 for e in gbm.edges if not e.is_manifold)
seen, shells = set(), 0
for v in gbm.verts:
    if v.index in seen:
        continue
    shells += 1
    stack = [v]
    while stack:
        x = stack.pop()
        if x.index in seen:
            continue
        seen.add(x.index)
        stack.extend(e.other_vert(x) for e in x.link_edges)
tris = sum(len(f.verts) - 2 for f in gbm.faces)
report["closed"] = {"shells": shells, "open_edges": open_edges, "pass": shells == 1 and open_edges == 0}
report["budget"] = {"tris": tris, "limit": a.tris, "pass": tris <= a.tris}

sbm = world_bm(src, weld=False)
s_bvh = BVHTree.FromBMesh(sbm)
g_bvh = BVHTree.FromBMesh(gbm)
rng = np.random.default_rng(0)


def distances(from_bm, to_bvh, n=20000):
    verts = from_bm.verts
    idx = rng.choice(len(verts), size=min(n, len(verts)), replace=False)
    verts.ensure_lookup_table()
    d = []
    for i in idx:
        hit = to_bvh.find_nearest(verts[int(i)].co)
        if hit[0] is not None:
            d.append(hit[3])
    return np.array(d) / H


# Game -> source only: TRELLIS keeps interior layers (a body under a jacket) that the
# watertight remesh rightly fills, so source -> game would count those as error.
# The silhouette gate covers missing outer parts.
d1 = distances(gbm, s_bvh)
d2 = distances(sbm, g_bvh)
p95 = float(np.percentile(d1, 95))
dmax = float(d1.max())
report["shape"] = {"p95": round(p95, 5), "max": round(dmax, 5),
                   "source_to_game_p95": round(float(np.percentile(d2, 95)), 5), "limit_p95": LIMITS["shape_p95"],
                   "limit_max": LIMITS["shape_max"], "pass": bool(p95 <= LIMITS["shape_p95"] and dmax <= LIMITS["shape_max"])}

# Front orthographic renders, flat texture colour, transparent background.
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light = "FLAT"
sc.display.shading.color_type = "TEXTURE"
sc.render.film_transparent = True
sc.view_settings.view_transform = "Standard"
S = 768
sc.render.resolution_x = sc.render.resolution_y = S
for o in src + game:
    for slot in o.material_slots:
        m = slot.material
        if m and m.node_tree:
            bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
            if bsdf and bsdf.inputs["Base Color"].links:
                m.node_tree.nodes.active = bsdf.inputs["Base Color"].links[0].from_node
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.type = "ORTHO"
cam.data.ortho_scale = max(ghi.x - glo.x, H) * 1.05
sc.collection.objects.link(cam)
sc.camera = cam
cam.location = Vector(((glo.x + ghi.x) / 2, glo.y - 3.0, (glo.z + ghi.z) / 2))
cam.rotation_euler = (math.pi / 2, 0, 0)


def render(show, hide, tag):
    for o in show:
        o.hide_render = False
    for o in hide:
        o.hide_render = True
    sc.render.filepath = a.out + f".{tag}.png"
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(sc.render.filepath)
    px = np.empty(S * S * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    return px.reshape(S, S, 4)


A = render(src, game, "source")
B = render(game, src, "game")
ma, mb = A[..., 3] > 0.5, B[..., 3] > 0.5
iou = float((ma & mb).sum() / max(1, (ma | mb).sum()))
both = ma & mb
# Ignore a 3 px rim: outline pixels differ from tiny misalignment, not texture faults.
for _ in range(3):
    both = both & np.roll(both, 1, 0) & np.roll(both, -1, 0) & np.roll(both, 1, 1) & np.roll(both, -1, 1)
diff = np.abs(A[..., :3] - B[..., :3]).max(axis=2)[both] * 255
# A speck differs from every source pixel within 2 px; colour edges that moved a
# fraction of a pixel do not.
near = np.full((S, S), np.inf, dtype=np.float32)
for dy in range(-2, 3):
    for dx in range(-2, 3):
        shifted = np.roll(np.roll(A[..., :3], dy, 0), dx, 1)
        near = np.minimum(near, np.abs(shifted - B[..., :3]).max(axis=2))
spk = (near * 255 > 60) & both
specks_png = np.zeros((S, S, 4), dtype=np.float32)
specks_png[..., 0] = spk
specks_png[..., 3] = 1.0
simg = bpy.data.images.new("specks", S, S, alpha=True)
simg.pixels.foreach_set(specks_png.ravel())
simg.filepath_raw = a.out + ".specks.png"
simg.file_format = "PNG"
simg.save()
report["silhouette"] = {"iou": round(iou, 4), "limit": LIMITS["silhouette_iou"], "pass": iou >= LIMITS["silhouette_iou"]}
speck_fraction = float(spk.sum() / max(1, both.sum()))
report["texture"] = {"mean_diff": round(float(diff.mean()), 2), "speck_fraction": round(speck_fraction, 5),
                     "limit_mean": LIMITS["texture_mean"], "limit_specks": LIMITS["texture_specks"],
                     "pass": bool(diff.mean() <= LIMITS["texture_mean"] and speck_fraction <= LIMITS["texture_specks"])}

skinned = [o for o in game if o.vertex_groups and any(m.type == "ARMATURE" for m in o.modifiers)]
if skinned:
    o = skinned[0]
    unweighted = sum(1 for v in o.data.vertices if not any(g.weight > 1e-4 for g in v.groups))
    max_inf = max(sum(1 for g in v.groups if g.weight > 1e-4) for v in o.data.vertices)
    report["rig"] = {"unweighted": unweighted, "max_influences": max_inf, "pass": unweighted == 0 and max_inf <= 4}

report["all_pass"] = all(v["pass"] for v in report.values() if isinstance(v, dict))
with open(a.out, "w") as f:
    json.dump(report, f, indent=1)
for k, v in report.items():
    print("GATE", k, json.dumps(v))

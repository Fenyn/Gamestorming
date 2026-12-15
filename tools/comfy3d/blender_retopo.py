"""TRELLIS GLB to a game mesh: watertight remesh, budget reduction, UVs, baked colour and normals.

    blender -b --factory-startup --python tools/comfy3d/blender_retopo.py -- in.glb out_dir \
        [--height 1.8] [--method decimate|quadriflow] [--faces 20000] [--tex 2048] [--voxel-div 300]

Writes out_dir/<stem>.blend, out_dir/<stem>_retopo.glb and the baked PNGs.
The .blend keeps three objects: Source (TRELLIS), Watertight (voxel remesh) and Retopo.
"""

import argparse
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy

argv = sys.argv[sys.argv.index("--") + 1:]
ap = argparse.ArgumentParser()
ap.add_argument("glb", type=Path)
ap.add_argument("out", type=Path)
ap.add_argument("--height", type=float, default=1.8, help="world height in metres after import")
ap.add_argument("--method", choices=["decimate", "quadriflow"], default="decimate",
                help="decimate: QEM collapse to --faces triangles. quadriflow: quad remesh to --faces quads")
ap.add_argument("--faces", type=int, default=20000, help="target triangles (decimate) or quads (quadriflow)")
ap.add_argument("--no-shrink", action="store_true", help="skip the shrinkwrap after QuadriFlow")
ap.add_argument("--tex", type=int, default=2048)
ap.add_argument("--voxel-div", type=int, default=300, help="voxel size = height / this")
ap.add_argument("--cage", type=float, default=0.004, help="bake cage extrusion as a fraction of height")
ap.add_argument("--ray", type=float, default=0.02, help="bake max ray distance as a fraction of height")
ap.add_argument("--min-shell", type=float, default=0.01, help="drop pieces smaller than this fraction of the largest")
ap.add_argument("--uv-angle", type=float, default=66.0, help="Smart UV angle limit in degrees")
ap.add_argument("--uv-smooth", type=int, default=60, help="smoothing iterations on the UV charting copy")
a = ap.parse_args(argv)
a.out.mkdir(parents=True, exist_ok=True)
stem = a.glb.stem


def select_only(*objs, active=None):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active or objs[0]


def duplicate(obj, name):
    dup = obj.copy()
    dup.data = obj.data.copy()
    dup.name = dup.data.name = name
    bpy.context.scene.collection.objects.link(dup)
    return dup


def holes(obj, weld=True):
    """Non-manifold edge count. glTF splits vertices along UV seams, so weld those first."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    if weld:
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5 * max(obj.dimensions))
    n = sum(1 for e in bm.edges if not e.is_manifold)
    bm.free()
    return n


def shells(obj):
    """Connected piece count; a split wrist or neck shows up as more than one."""
    links = [[] for _ in obj.data.vertices]
    for e in obj.data.edges:
        a_, b_ = e.vertices
        links[a_].append(b_)
        links[b_].append(a_)
    seen = [False] * len(links)
    count = 0
    for start in range(len(links)):
        if seen[start]:
            continue
        count += 1
        stack = [start]
        while stack:
            x = stack.pop()
            if not seen[x]:
                seen[x] = True
                stack.extend(links[x])
    return count


def drop_small_shells(obj, fraction, inverted=False):
    """Delete connected pieces with fewer faces than fraction x the largest piece.
    With inverted=True also delete pieces whose signed volume is negative: TRELLIS's
    UDF remesh leaves an inward-facing inner wall that bake rays can land on."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    if inverted:
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5 * max(obj.dimensions))
    bm.faces.ensure_lookup_table()
    seen = set()
    parts = []
    for f in bm.faces:
        if f.index in seen:
            continue
        part, stack = [], [f]
        while stack:
            x = stack.pop()
            if x.index in seen:
                continue
            seen.add(x.index)
            part.append(x)
            for e in x.edges:
                stack.extend(e.link_faces)
        parts.append(part)
    def signed_volume(part):
        v = 0.0
        for f in part:
            cos = [l.vert.co for l in f.loops]
            for i in range(1, len(cos) - 1):
                v += cos[0].dot(cos[i].cross(cos[i + 1])) / 6.0
        return v

    biggest = max(len(p) for p in parts)
    drop = [p for p in parts if len(p) < fraction * biggest or (inverted and signed_volume(p) < 0)]
    for p in drop:
        bmesh.ops.delete(bm, geom=p, context="FACES")
    bm.to_mesh(obj.data)
    bm.free()
    return len(drop)


bpy.ops.wm.read_factory_settings(use_empty=True)
try:
    bpy.ops.import_scene.gltf(filepath=str(a.glb), merge_vertices=True)
except TypeError:
    bpy.ops.import_scene.gltf(filepath=str(a.glb))
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
select_only(*meshes)
if len(meshes) > 1:
    bpy.ops.object.join()
src = bpy.context.view_layer.objects.active
src.name = "Source"
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for o in list(bpy.context.scene.objects):
    if o.type != "MESH":
        bpy.data.objects.remove(o)

# Feet on the ground, centred, scaled to the requested height.
zs = [v.co.z for v in src.data.vertices]
xs = [v.co.x for v in src.data.vertices]
ys = [v.co.y for v in src.data.vertices]
s = a.height / (max(zs) - min(zs))
ox, oy, oz = (max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2, min(zs)
for v in src.data.vertices:
    v.co.x, v.co.y, v.co.z = (v.co.x - ox) * s, (v.co.y - oy) * s, (v.co.z - oz) * s
src.data.update()
bpy.context.view_layer.update()
src_dropped = drop_small_shells(src, 0.001)
print(f"SOURCE faces={len(src.data.polygons)} dims={tuple(round(d, 3) for d in src.dimensions)} "
      f"shells={shells(src)} dropped={src_dropped} open_edges={holes(src)}")

wt = duplicate(src, "Watertight")
wt.data.materials.clear()
voxel = a.height / a.voxel_div
mod = wt.modifiers.new("voxel", "REMESH")
mod.mode = "VOXEL"
mod.voxel_size = voxel
mod.adaptivity = 0.0
select_only(wt)
bpy.ops.object.modifier_apply(modifier=mod.name)
dropped = drop_small_shells(wt, a.min_shell)
print(f"WATERTIGHT faces={len(wt.data.polygons)} shells={shells(wt)} dropped={dropped} open_edges={holes(wt, weld=False)}")

rt = duplicate(wt, "Retopo")
select_only(rt)


def decimate_to(obj, tris):
    have = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    dec = obj.modifiers.new("decimate", "DECIMATE")
    dec.ratio = min(1.0, tris / have)
    dec.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=dec.name)


if a.method == "quadriflow":
    # QuadriFlow rejects any edge shorter than 1e-4 units, and dual contouring leaves
    # edges down to ~1e-7 m. Run it at 10000x scale, then scale back.
    QF_SCALE = 10000.0
    rt.scale = (QF_SCALE,) * 3
    bpy.ops.object.transform_apply(scale=True)
    try:
        res = bpy.ops.object.quadriflow_remesh(target_faces=a.faces, use_mesh_symmetry=False, use_preserve_sharp=False, seed=0)
        print("QUADRIFLOW", res)
    except RuntimeError as e:
        print("QUADRIFLOW failed:", e)
    rt.scale = (1.0 / QF_SCALE,) * 3
    bpy.ops.object.transform_apply(scale=True)
    if len(rt.data.polygons) == len(wt.data.polygons):
        decimate_to(rt, a.faces * 2)
        print("FALLBACK decimate")
    if not a.no_shrink:
        sw = rt.modifiers.new("shrink", "SHRINKWRAP")
        sw.target = wt
        sw.wrap_method = "NEAREST_SURFACEPOINT"
        bpy.ops.object.modifier_apply(modifier=sw.name)
else:
    decimate_to(rt, a.faces)
quads = sum(1 for p in rt.data.polygons if len(p.vertices) == 4)
print(f"RETOPO faces={len(rt.data.polygons)} quads={quads} shells={shells(rt)} open_edges={holes(rt, weld=False)}")

# Smart UV groups faces by normal angle. On a decimated surface the normals are
# noisy and it cuts hundreds of tiny islands, which bleed and speckle at every seam.
# Chart a heavily smoothed copy (same topology), copy its UVs back, then repack.
proxy = duplicate(rt, "UVProxy")
sm = proxy.modifiers.new("smooth", "SMOOTH")
sm.factor = 1.0
sm.iterations = a.uv_smooth
select_only(proxy)
bpy.ops.object.modifier_apply(modifier=sm.name)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(a.uv_angle), island_margin=0.0)
bpy.ops.object.mode_set(mode="OBJECT")
src_uv = proxy.data.uv_layers.active.data
if not rt.data.uv_layers:
    rt.data.uv_layers.new()
dst_uv = rt.data.uv_layers.active.data
for i in range(len(dst_uv)):
    dst_uv[i].uv = src_uv[i].uv
bpy.data.objects.remove(proxy)
select_only(rt)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.select_all(action="SELECT")
# Keep the charts but relax each one with SLIM (Blender 4.3+), which measured lower
# distortion than xatlas in Hunyuan3D Studio's comparison.
bpy.ops.uv.seams_from_islands()
try:
    bpy.ops.uv.unwrap(method="MINIMUM_STRETCH", margin=0.004)
except TypeError:
    bpy.ops.uv.unwrap(method="CONFORMAL", margin=0.004)
bpy.ops.uv.average_islands_scale()
bpy.ops.uv.pack_islands(margin=0.004, rotate=True)
bpy.ops.object.mode_set(mode="OBJECT")
bm = bmesh.new()
bm.from_mesh(rt.data)
uv_layer = bm.loops.layers.uv.active
seen, islands = set(), 0
for f in bm.faces:
    if f.index in seen:
        continue
    islands += 1
    stack = [f]
    while stack:
        x = stack.pop()
        if x.index in seen:
            continue
        seen.add(x.index)
        for loop in x.loops:
            e = loop.edge
            for g in e.link_faces:
                if g.index in seen:
                    continue
                # Same island when both faces share the edge's UVs.
                la = next(l for l in g.loops if l.edge == e)
                if (la.link_loop_next[uv_layer].uv - loop[uv_layer].uv).length < 1e-6 and \
                        (la[uv_layer].uv - loop.link_loop_next[uv_layer].uv).length < 1e-6:
                    stack.append(g)
bm.free()
print(f"UV islands={islands}")
bpy.ops.object.shade_smooth()

# The same mesh back in TRELLIS's coordinates, for baking in ComfyUI from the voxel
# colours (comfy_texture.py). transform.json undoes it afterwards.
(a.out / "transform.json").write_text(json.dumps({"scale": s, "offset": [ox, oy, oz], "height": a.height}))
ts = duplicate(rt, "TrellisSpace")
for v in ts.data.vertices:
    v.co.x, v.co.y, v.co.z = v.co.x / s + ox, v.co.y / s + oy, v.co.z / s + oz
ts.data.materials.clear()
select_only(ts)
bpy.ops.export_scene.gltf(filepath=str(a.out / f"{stem}_trellis_space.glb"), export_format="GLB", use_selection=True)
bpy.data.objects.remove(ts)
select_only(rt)

scene = bpy.context.scene
try:
    scene.render.engine = "CYCLES"
except TypeError as e:
    sys.exit(f"Cycles unavailable: {e}")
scene.cycles.samples = 4
scene.render.bake.use_selected_to_active = True
# A wide cage starts rays inside overhangs (hood over face, cape over arms) and
# bakes the overhang's colour onto the skin under it.
scene.render.bake.cage_extrusion = a.height * a.cage
scene.render.bake.max_ray_distance = a.height * a.ray
scene.render.bake.margin = 16
scene.render.bake.margin_type = "EXTEND"

mat = bpy.data.materials.new("Retopo")
mat.use_nodes = True
rt.data.materials.clear()
rt.data.materials.append(mat)
nt = mat.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")


def bake(kind, colorspace, **kw):
    img = bpy.data.images.new(f"{stem}_{kind.lower()}", a.tex, a.tex, alpha=False)
    img.colorspace_settings.name = colorspace
    node = nt.nodes.new("ShaderNodeTexImage")
    node.image = img
    nt.nodes.active = node
    select_only(src, rt, active=rt)
    bpy.ops.object.bake(type=kind, **kw)
    path = a.out / f"{stem}_{kind.lower()}.png"
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()
    print("BAKED", path)
    return node


# Cycles' diffuse colour pass scales by (1 - metallic), which darkens TRELLIS's metal
# guesses. Route the source base colour through emission and bake that instead.
saved_links = []
for m in src.data.materials:
    snt = m.node_tree
    sb = next(n for n in snt.nodes if n.type == "BSDF_PRINCIPLED")
    out = next(n for n in snt.nodes if n.type == "OUTPUT_MATERIAL")
    em = snt.nodes.new("ShaderNodeEmission")
    if sb.inputs["Base Color"].links:
        snt.links.new(sb.inputs["Base Color"].links[0].from_socket, em.inputs["Color"])
    else:
        em.inputs["Color"].default_value = sb.inputs["Base Color"].default_value
    saved_links.append((snt, out, sb, em))
    snt.links.new(em.outputs["Emission"], out.inputs["Surface"])
col = bake("EMIT", "sRGB")
for snt, out, sb, em in saved_links:
    snt.links.new(sb.outputs["BSDF"], out.inputs["Surface"])
    snt.nodes.remove(em)
nrm = bake("NORMAL", "Non-Color")
nt.links.new(col.outputs["Color"], bsdf.inputs["Base Color"])
nmap = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(nrm.outputs["Color"], nmap.inputs["Color"])
nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
bsdf.inputs["Roughness"].default_value = 0.8

src.hide_render = wt.hide_render = True
src.hide_set(True)
wt.hide_set(True)
bpy.ops.wm.save_as_mainfile(filepath=str(a.out / f"{stem}.blend"))
select_only(rt)
bpy.ops.export_scene.gltf(filepath=str(a.out / f"{stem}_retopo.glb"), export_format="GLB", use_selection=True)
print("EXPORTED", a.out / f"{stem}_retopo.glb")

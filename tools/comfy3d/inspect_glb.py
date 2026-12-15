"""Report mesh stats and render preview views of a GLB in headless Blender.

    blender -b --factory-startup --python tools/comfy3d/inspect_glb.py -- model.glb out_prefix [size]

Prints faces, verts, boundary and non-manifold edge counts (both 0 means
watertight), materials with their image textures, and world bounds. Writes
<out_prefix>_sheet.png (front, 3/4, side, back) using Workbench with texture colour.
"""

import math
import sys

import bmesh
import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
glb, out_prefix = argv[0], argv[1]
size = int(argv[2]) if len(argv) > 2 else 450

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]

lo = Vector((1e9, 1e9, 1e9))
hi = Vector((-1e9, -1e9, -1e9))
for o in meshes:
    me = o.data
    bm = bmesh.new()
    bm.from_mesh(me)
    # glTF splits vertices along UV seams; weld by position so only real holes count.
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5 * max(o.dimensions))
    bm.verts.index_update()
    boundary = sum(1 for e in bm.edges if e.is_boundary)
    nonman = sum(1 for e in bm.edges if not e.is_manifold)
    shells = 0
    seen = set()
    for v in bm.verts:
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
    bm.free()
    print(f"MESH {o.name}: faces={len(me.polygons)} verts={len(me.vertices)} "
          f"boundary_edges={boundary} non_manifold_edges={nonman} shells={shells} uv_layers={len(me.uv_layers)}")
    for slot in o.material_slots:
        m = slot.material
        imgs = []
        if m and m.node_tree:
            for n in m.node_tree.nodes:
                if n.type == "TEX_IMAGE" and n.image:
                    imgs.append(f"{n.image.name} {n.image.size[0]}x{n.image.size[1]}")
            # Workbench shows the active image node; make it the base colour, not the normal map.
            bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
            if bsdf and bsdf.inputs["Base Color"].links:
                m.node_tree.nodes.active = bsdf.inputs["Base Color"].links[0].from_node
        print(f"  material {m.name if m else None}: {imgs}")
    for c in o.bound_box:
        w = o.matrix_world @ Vector(c)
        lo = Vector(map(min, lo, w))
        hi = Vector(map(max, hi, w))
print(f"BOUNDS min={tuple(round(x, 3) for x in lo)} max={tuple(round(x, 3) for x in hi)} "
      f"size={tuple(round(x, 3) for x in hi - lo)}")

scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "TEXTURE"
scene.render.resolution_x = scene.render.resolution_y = size
scene.render.film_transparent = False
world = bpy.data.worlds.new("w")
scene.world = world
world.color = (0.18, 0.18, 0.2)

center = (lo + hi) / 2
radius = (hi - lo).length / 2
cam_data = bpy.data.cameras.new("cam")
cam_data.lens = 50
cam = bpy.data.objects.new("cam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam
dist = radius / math.tan(cam_data.angle / 2) * 1.05

import numpy as np

# Yaw 0 looks from -Y, the front of a TRELLIS character after Blender's glTF import.
# Flat props can come out facing +Y, so the sheet always includes the back.
tiles = []
for yaw in (0.0, 40.0, 90.0, 180.0):
    a = math.radians(yaw)
    cam.location = center + Vector((math.sin(a) * dist, -math.cos(a) * dist, radius * 0.15))
    cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = f"{out_prefix}_tmp_{int(yaw)}.png"
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(scene.render.filepath)
    px = np.empty(size * size * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    tiles.append(px.reshape(size, size, 4))
sheet = np.concatenate(tiles, axis=1)
out = bpy.data.images.new("sheet", size * len(tiles), size, alpha=False)
out.pixels.foreach_set(sheet.ravel())
out.filepath_raw = f"{out_prefix}_sheet.png"
out.file_format = "PNG"
out.save()
print("RENDER", out.filepath_raw)

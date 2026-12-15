"""Orthographic front render of a character mesh for 2D joint detection.

    blender -b --factory-startup --python tools/comfy3d/rig_front.py -- mesh.glb out_dir [size]

Writes out_dir/front.png and out_dir/front_camera.json. The camera looks along +Y
(the character faces -Y after Blender's glTF import), so image pixel (u, v) maps to
world x = cx + (u / size - 0.5) * ortho and z = cz + (0.5 - v / size) * ortho.
"""

import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
glb, out = argv[0], Path(argv[1])
size = int(argv[2]) if len(argv) > 2 else 1024
out.mkdir(parents=True, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
lo = Vector((1e9,) * 3)
hi = Vector((-1e9,) * 3)
for o in meshes:
    for c in o.bound_box:
        w = o.matrix_world @ Vector(c)
        lo = Vector(map(min, lo, w))
        hi = Vector(map(max, hi, w))
    for slot in o.material_slots:
        m = slot.material
        if m and m.node_tree:
            bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
            if bsdf and bsdf.inputs["Base Color"].links:
                m.node_tree.nodes.active = bsdf.inputs["Base Color"].links[0].from_node

center = (lo + hi) / 2
ortho = max(hi.x - lo.x, hi.z - lo.z) * 1.08
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light = "STUDIO"
sc.display.shading.color_type = "TEXTURE"
sc.render.resolution_x = sc.render.resolution_y = size
sc.world = bpy.data.worlds.new("w")
sc.world.color = (1, 1, 1)
sc.view_settings.view_transform = "Standard"
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.type = "ORTHO"
cam.data.ortho_scale = ortho
sc.collection.objects.link(cam)
sc.camera = cam
cam.location = Vector((center.x, lo.y - (hi.y - lo.y) - 1.0, center.z))
cam.rotation_euler = (math.pi / 2, 0, 0)
sc.render.filepath = str(out / "front.png")
bpy.ops.render.render(write_still=True)
(out / "front_camera.json").write_text(json.dumps({
    "size": size, "ortho": ortho, "cx": center.x, "cz": center.z,
    "bounds_min": list(lo), "bounds_max": list(hi)}, indent=1))
print("FRONT", sc.render.filepath)

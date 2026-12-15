"""Move a GLB from TRELLIS coordinates to game coordinates using blender_retopo's transform.json,
and optionally bake its normal map from the TRELLIS GLB.

    blender -b --factory-startup --python tools/comfy3d/game_space.py -- in.glb transform.json out.glb [source.glb tex]
"""

import json
import sys
from pathlib import Path

import bpy

args = sys.argv[sys.argv.index("--") + 1:]
src_path, tf, dst = args[:3]
source = args[3] if len(args) > 3 else None
tex = int(args[4]) if len(args) > 4 else 2048
t = json.loads(open(tf).read())
s = t["scale"]
ox, oy, oz = t["offset"]
height = t["height"]


def import_joined(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    for o in new:
        if o.name in bpy.data.objects and o.type != "MESH":
            bpy.data.objects.remove(o)
    for v in obj.data.vertices:
        v.co.x, v.co.y, v.co.z = (v.co.x - ox) * s, (v.co.y - oy) * s, (v.co.z - oz) * s
    obj.data.update()
    return obj


bpy.ops.wm.read_factory_settings(use_empty=True)
game = import_joined(src_path)
game.name = "Game"

if source:
    high = import_joined(source)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 4
    sc.render.bake.use_selected_to_active = True
    sc.render.bake.cage_extrusion = height * 0.004
    sc.render.bake.max_ray_distance = height * 0.02
    sc.render.bake.margin = 16
    sc.render.bake.margin_type = "EXTEND"
    mat = game.active_material
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    img = bpy.data.images.new(f"{Path(dst).stem}_normal", tex, tex, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    node = nt.nodes.new("ShaderNodeTexImage")
    node.image = img
    nt.nodes.active = node
    bpy.ops.object.select_all(action="DESELECT")
    high.select_set(True)
    game.select_set(True)
    bpy.context.view_layer.objects.active = game
    bpy.ops.object.bake(type="NORMAL")
    img.pack()
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(node.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    bpy.data.objects.remove(high)
    print("GAMESPACE normal map baked", tex)

bpy.ops.object.select_all(action="DESELECT")
game.select_set(True)
bpy.context.view_layer.objects.active = game
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", use_selection=True)
print("GAMESPACE", dst, "faces", len(game.data.polygons))

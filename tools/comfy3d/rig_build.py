"""Build a Godot-humanoid armature from DWPose joints and skin a game mesh to it.

    blender -b --factory-startup --python tools/comfy3d/rig_build.py -- mesh.glb rig_dir out_dir

rig_dir holds front_camera.json (rig_front.py) and pose.json (pose2d.py). Writes
out_dir/<stem>_rigged.glb, <stem>_rigged.blend and <stem>_poses.png (rest and test poses).
Bone names follow Godot's SkeletonProfileHumanoid so animations retarget by name.
"""

import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Quaternion, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

argv = sys.argv[sys.argv.index("--") + 1:]
glb, rig_dir, out = Path(argv[0]), Path(argv[1]), Path(argv[2])
out.mkdir(parents=True, exist_ok=True)
cam = json.loads((rig_dir / "front_camera.json").read_text())
pose = json.loads((rig_dir / "pose.json").read_text())
CONF = 0.3

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(glb))
mesh = next(o for o in bpy.context.scene.objects if o.type == "MESH")
for o in list(bpy.context.scene.objects):
    if o is not mesh:
        bpy.data.objects.remove(o)
mesh.parent = None
bpy.context.view_layer.objects.active = mesh
mesh.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

deps = bpy.context.evaluated_depsgraph_get()
bvh = BVHTree.FromObject(mesh, deps)
lo = Vector(cam["bounds_min"])
hi = Vector(cam["bounds_max"])
H = hi.z - lo.z
size, ortho, cx, cz = cam["size"], cam["ortho"], cam["cx"], cam["cz"]
sx = size / pose["size"][0]
sy = size / pose["size"][1]


def to_xz(p):
    u, v = p[0] * sx, p[1] * sy
    return cx + (u / size - 0.5) * ortho, cz + (0.5 - v / size) * ortho


def mid_depth(x, z, fallback):
    """Centre of the body along Y at (x, z): halfway between the front and back surfaces."""
    front = bvh.ray_cast(Vector((x, lo.y - 1.0, z)), Vector((0, 1, 0)))
    back = bvh.ray_cast(Vector((x, hi.y + 1.0, z)), Vector((0, -1, 0)))
    if front[0] is None or back[0] is None:
        return fallback
    return (front[0].y + back[0].y) / 2


def point(p, fallback_y=None):
    if p is None or p[2] < CONF:
        return None
    x, z = to_xz(p)
    return Vector((x, mid_depth(x, z, fallback_y if fallback_y is not None else (lo.y + hi.y) / 2), z))


B = pose["body"]
J = {k: point(B[i]) for k, i in {
    "nose": 0, "neck": 1, "r_sho": 2, "r_elb": 3, "r_wri": 4, "l_sho": 5, "l_elb": 6, "l_wri": 7,
    "r_hip": 8, "r_knee": 9, "r_ank": 10, "l_hip": 11, "l_knee": 12, "l_ank": 13}.items()}
missing = [k for k, v in J.items() if v is None]
if missing:
    sys.exit(f"RIG missing body joints: {missing}")

hip_c = (J["r_hip"] + J["l_hip"]) / 2
neck = J["neck"]
spine = [hip_c.lerp(neck, t) for t in (0.0, 0.18, 0.45, 0.72, 1.0)]
head_base = neck.lerp(J["nose"], 0.45)
head_top = Vector((head_base.x, head_base.y, hi.z))


def toe_tip(ankle):
    """Most forward (-Y) mesh vertex below the ankle, near its x."""
    best = None
    for v in mesh.data.vertices:
        c = v.co
        if c.z < ankle.z and abs(c.x - ankle.x) < 0.06 * H and (best is None or c.y < best.y):
            best = c.copy()
    return best or ankle + Vector((0, -0.12 * H, -ankle.z))


bones = []  # (name, head, tail, parent)


def add(name, head, tail, parent):
    bones.append((name, head.copy(), tail.copy(), parent))


add("Hips", spine[0], spine[1], None)
add("Spine", spine[1], spine[2], "Hips")
add("Chest", spine[2], spine[3], "Spine")
add("UpperChest", spine[3], spine[4], "Chest")
add("Neck", spine[4], head_base, "UpperChest")
add("Head", head_base, head_top, "Neck")

FINGERS = [("Thumb", ("Metacarpal", "Proximal", "Distal"), (1, 2, 3, 4)),
           ("Index", ("Proximal", "Intermediate", "Distal"), (5, 6, 7, 8)),
           ("Middle", ("Proximal", "Intermediate", "Distal"), (9, 10, 11, 12)),
           ("Ring", ("Proximal", "Intermediate", "Distal"), (13, 14, 15, 16)),
           ("Little", ("Proximal", "Intermediate", "Distal"), (17, 18, 19, 20))]
finger_report = {}
for side, s in (("Left", "l"), ("Right", "r")):
    sho, elb, wri = J[f"{s}_sho"], J[f"{s}_elb"], J[f"{s}_wri"]
    add(f"{side}Shoulder", spine[4].lerp(sho, 0.2), sho, "UpperChest")
    add(f"{side}UpperArm", sho, elb, f"{side}Shoulder")
    add(f"{side}LowerArm", elb, wri, f"{side}UpperArm")
    hand = pose["left_hand" if side == "Left" else "right_hand"]
    hp = [point(q, wri.y) if q else None for q in hand] if len(hand) == 21 else [None] * 21
    good = sum(1 for q in hp[1:] if q is not None)
    finger_report[side] = good
    knuckle = hp[9] if hp[9] is not None else wri + (wri - elb).normalized() * 0.05 * H
    add(f"{side}Hand", wri, knuckle, f"{side}LowerArm")
    if good >= 16:
        for fname, parts, idx in FINGERS:
            chain = [hp[i] for i in idx]
            if any(c is None for c in chain):
                continue
            parent = f"{side}Hand"
            for part, a_, b_ in zip(parts, chain[:-1], chain[1:]):
                if (b_ - a_).length < 1e-4:
                    continue
                add(f"{side}{fname}{part}", a_, b_, parent)
                parent = f"{side}{fname}{part}"
    hip, knee, ank = J[f"{s}_hip"], J[f"{s}_knee"], J[f"{s}_ank"]
    tip = toe_tip(ank)
    ball = Vector((ank.x, ank.y + (tip.y - ank.y) * 0.65, max(0.02 * H, tip.z)))
    add(f"{side}UpperLeg", hip, knee, "Hips")
    add(f"{side}LowerLeg", knee, ank, f"{side}UpperLeg")
    add(f"{side}Foot", ank, ball, f"{side}LowerLeg")
    add(f"{side}Toes", ball, Vector((tip.x, tip.y, ball.z)), f"{side}Foot")

arm_data = bpy.data.armatures.new("Skeleton")
arm = bpy.data.objects.new("Skeleton", arm_data)
bpy.context.scene.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="EDIT")
eb = arm_data.edit_bones
for name, head, tail, parent in bones:
    b = eb.new(name)
    b.head, b.tail = head, tail
    if parent:
        b.parent = eb[parent]
        b.use_connect = (eb[parent].tail - head).length < 1e-4
bpy.ops.armature.select_all(action="SELECT")
bpy.ops.armature.calculate_roll(type="GLOBAL_POS_Z")
bpy.ops.object.mode_set(mode="OBJECT")
print(f"RIG bones={len(bones)} fingers_detected={finger_report}")

def bind_heat(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")


def bare_count(obj):
    return sum(1 for v in obj.data.vertices if not any(g.weight > 1e-4 for g in v.groups))


bind_heat(mesh)
bare = bare_count(mesh)
if bare > 0.01 * len(mesh.data.vertices):
    # Heat weighting fails on decimated meshes with sliver triangles. Weight a clean,
    # evenly tessellated voxel copy instead and transfer the weights across.
    print(f"WEIGHTS heat left {bare} bare vertices; binding a voxel proxy")
    proxy = mesh.copy()
    proxy.data = mesh.data.copy()
    proxy.name = "WeightProxy"
    bpy.context.scene.collection.objects.link(proxy)
    proxy.vertex_groups.clear()
    for m in list(proxy.modifiers):
        proxy.modifiers.remove(m)
    proxy.parent = None
    vm = proxy.modifiers.new("voxel", "REMESH")
    vm.mode = "VOXEL"
    vm.voxel_size = H / 200
    bpy.ops.object.select_all(action="DESELECT")
    proxy.select_set(True)
    bpy.context.view_layer.objects.active = proxy
    bpy.ops.object.modifier_apply(modifier=vm.name)
    bind_heat(proxy)
    print(f"WEIGHTS proxy bare={bare_count(proxy)} of {len(proxy.data.vertices)}")
    mesh.vertex_groups.clear()
    for vg in proxy.vertex_groups:
        mesh.vertex_groups.new(name=vg.name)
    dt = mesh.modifiers.new("weights", "DATA_TRANSFER")
    dt.object = proxy
    dt.use_vert_data = True
    dt.data_types_verts = {"VGROUP_WEIGHTS"}
    dt.vert_mapping = "POLYINTERP_NEAREST"
    dt.layers_vgroup_select_src = "ALL"
    dt.layers_vgroup_select_dst = "NAME"
    bpy.ops.object.select_all(action="DESELECT")
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = mesh
    bpy.ops.object.modifier_move_to_index(modifier=dt.name, index=0)
    bpy.ops.object.modifier_apply(modifier=dt.name)
    bpy.data.objects.remove(proxy)

groups = {g.index: g.name for g in mesh.vertex_groups}
unweighted = sum(1 for v in mesh.data.vertices if not any(g.weight > 1e-4 for g in v.groups))
max_inf = max((sum(1 for g in v.groups if g.weight > 1e-4) for v in mesh.data.vertices), default=0)
empty_bones = [b.name for b in arm_data.bones
               if not any(g.group in groups and groups[g.group] == b.name and g.weight > 1e-4
                          for v in mesh.data.vertices for g in v.groups)]
print(f"WEIGHTS unweighted_verts={unweighted} of {len(mesh.data.vertices)} max_influences={max_inf} "
      f"bones_without_weights={empty_bones}")

# Heat weighting can leave a few vertices with no weight (tight creases, between
# fingers). Give each the weights of its nearest weighted vertex.
weighted = [v for v in mesh.data.vertices if any(g.weight > 1e-4 for g in v.groups)]
if not weighted:
    sys.exit("RIG no vertex received any weight")
kd = KDTree(len(weighted))
for i, v in enumerate(weighted):
    kd.insert(v.co, i)
kd.balance()
filled = 0
for v in mesh.data.vertices:
    if any(g.weight > 1e-4 for g in v.groups):
        continue
    _, i, _ = kd.find(v.co)
    for g in weighted[i].groups:
        mesh.vertex_groups[g.group].add([v.index], g.weight, "REPLACE")
    filled += 1
print(f"WEIGHTS filled_from_neighbour={filled}")

# Godot and most engines take 4 influences per vertex.
bpy.ops.object.select_all(action="DESELECT")
mesh.select_set(True)
bpy.context.view_layer.objects.active = mesh
bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)

stem = glb.stem.replace("_retopo", "")
bpy.ops.wm.save_as_mainfile(filepath=str(out / f"{stem}_rigged.blend"))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=str(out / f"{stem}_rigged.glb"), export_format="GLB", use_selection=True)
print("EXPORTED", out / f"{stem}_rigged.glb")

# Test poses as world-axis rotations (axis, degrees), so they mean the same thing
# whatever roll a bone has. The character faces -Y; its left is +X.
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
# None as the axis means "toward the palm": the bone bends toward -Y (palms face the camera).
CURL = {f"{s}{f}{p}": (None, 70) for s in ("Left", "Right")
        for f in ("Index", "Middle", "Ring", "Little") for p in ("Proximal", "Intermediate", "Distal")}
TESTS = [
    ("rest", {}),
    ("arms_down", {"LeftUpperArm": (Y, 45), "RightUpperArm": (Y, -45)}),
    ("bend", {"LeftUpperArm": (Y, 45), "RightUpperArm": (Y, -45),
              "LeftLowerArm": (Z, -80), "RightLowerArm": (Z, 80),
              "LeftUpperLeg": (X, -60), "LeftLowerLeg": (X, 90), "Spine": (Z, 20)}),
    ("curl", {**CURL, "LeftUpperArm": (Y, 45), "RightUpperArm": (Y, -45)}),
]


def set_world_rotation(pb, axis, degrees):
    """Rotate a pose bone about a world axis, ignoring its rest roll (parents at rest)."""
    rest = pb.bone.matrix_local.to_3x3()
    if axis is None:
        d = (pb.bone.tail_local - pb.bone.head_local).normalized()
        axis = d.cross(Vector((0, -1, 0))).normalized()
    world = Quaternion(axis, math.radians(degrees)).to_matrix()
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = (rest.inverted() @ world @ rest).to_quaternion()
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light = "STUDIO"
sc.display.shading.color_type = "TEXTURE"
for slot in mesh.material_slots:
    m = slot.material
    if m and m.node_tree:
        bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf and bsdf.inputs["Base Color"].links:
            m.node_tree.nodes.active = bsdf.inputs["Base Color"].links[0].from_node
S = 450
sc.render.resolution_x = sc.render.resolution_y = S
sc.world = bpy.data.worlds.new("w")
sc.world.color = (0.18, 0.18, 0.2)
camo = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(camo)
sc.camera = camo
camo.data.type = "ORTHO"
camo.data.ortho_scale = max(hi.x - lo.x, H) * 1.1
camo.location = Vector((0.35 * H, lo.y - 2.0, (lo.z + hi.z) / 2 + 0.1 * H))
camo.rotation_euler = (Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, (lo.z + hi.z) / 2)) - camo.location).to_track_quat("-Z", "Y").to_euler()
tiles = []
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="POSE")
for tag, rots in TESTS:
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
    for name, (axis, deg) in rots.items():
        if name in arm.pose.bones:
            set_world_rotation(arm.pose.bones[name], axis, deg)
    bpy.context.view_layer.update()
    sc.render.filepath = str(out / f"_pose_{tag}.png")
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(sc.render.filepath)
    px = np.empty(S * S * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    tiles.append(px.reshape(S, S, 4))
bpy.ops.object.mode_set(mode="OBJECT")
sheet = np.concatenate(tiles, axis=1)
o = bpy.data.images.new("poses", S * len(tiles), S, alpha=False)
o.pixels.foreach_set(sheet.ravel())
o.filepath_raw = str(out / f"{stem}_poses.png")
o.file_format = "PNG"
o.save()
for tag, _ in TESTS:
    (out / f"_pose_{tag}.png").unlink(missing_ok=True)
print("POSES", o.filepath_raw)

"""Blender helpers for rebuilding a prop from clean separate parts. Import it from a build script:

    import sys; sys.path.insert(0, r"<repo>/tools/comfy3d")
    from partkit import Kit
    kit = Kit("bellows", mats_dir, tile={"oak": 0.6, "leather": 0.35})
    kit.group("Lid", pivot=(0, -0.36, 0.37))
    kit.slab("lid_board", outline, 0.44, 0.49, "oak", bevel=0.012, grain="y", group="Lid")
    kit.finish(out_dir, budget=8000)

    blender -b --factory-startup --python build_bellows.py

Blender axes: Z up, metres, ground at z=0. Blender +Y becomes Godot -Z, the usual front.

Every call makes one closed mesh with one material. UVMap is laid out in metres, so `tile`
(metres per texture repeat) gives every part the same texel density; `grain` turns the wood grain
(texture U) along an axis. finish() audits the parts, stops if the audit fails, bakes the UV2 mask
(R occlusion, G edge wear, B crevice), merges parts that share a group and a material, and writes
<name>.glb, <name>_mask.png, <name>_audit.json and <name>.blend.
"""

import json
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

AXES = {"x": 0, "y": 1, "z": 2}


def smooth_closed(points, n):
    """n points on a closed Catmull-Rom curve through the given 2D points, evenly spaced."""
    pts = [Vector(p) for p in points]
    k, fine = len(pts), []
    for i in range(k):
        a, b, c, d = pts[i - 1], pts[i], pts[(i + 1) % k], pts[(i + 2) % k]
        for s in range(40):
            t = s / 40
            fine.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                               + (3 * b - a - 3 * c + d) * t ** 3))
    return resample(fine + [fine[0]], n + 1)[:-1]


def resample(pts, n):
    """n points evenly spaced along an open polyline."""
    pts = [Vector(p) for p in pts]
    run = [0.0]
    for a, b in zip(pts, pts[1:]):
        run.append(run[-1] + (b - a).length)
    out, j = [], 0
    for i in range(n):
        want = run[-1] * i / (n - 1)
        while j < len(run) - 2 and run[j + 1] < want:
            j += 1
        span = run[j + 1] - run[j]
        out.append(pts[j].lerp(pts[j + 1], (want - run[j]) / span if span else 0))
    return out


def inset(outline, d):
    """Move a closed counter-clockwise 2D outline inward by d (negative goes outward)."""
    pts, out = [Vector(p) for p in outline], []
    for i, p in enumerate(pts):
        t = (pts[(i + 1) % len(pts)] - pts[i - 1]).normalized()
        out.append(p + Vector((-t.y, t.x)) * d)
    return out


class Kit:
    def __init__(self, name, mats_dir, tile=None):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.name, self.mats_dir, self.tile = name, Path(mats_dir), tile or {}
        self.parts, self.groups, self.rng = [], {}, random.Random(1)

    # ---- materials and bookkeeping

    def material(self, name):
        if name in bpy.data.materials:
            return bpy.data.materials[name]
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        nt = m.node_tree
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        uv = nt.nodes.new("ShaderNodeUVMap")
        uv.uv_map = "UVMap"

        def tex(kind, data):
            path = self.mats_dir / f"{name}_{kind}.png"
            if not path.exists():
                sys.exit(f"missing {path}: run make_material.py {name}")
            n = nt.nodes.new("ShaderNodeTexImage")
            n.image = bpy.data.images.load(str(path))
            if data:
                n.image.colorspace_settings.name = "Non-Color"
            nt.links.new(uv.outputs[0], n.inputs["Vector"])
            return n

        nt.links.new(tex("albedo", False).outputs["Color"], bsdf.inputs["Base Color"])
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(tex("orm", True).outputs["Color"], sep.inputs[0])
        nt.links.new(sep.outputs[1], bsdf.inputs["Roughness"])
        nt.links.new(sep.outputs[2], bsdf.inputs["Metallic"])
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.uv_map = "UVMap"
        nt.links.new(tex("normal", True).outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
        return m

    def group(self, name, pivot=(0, 0, 0), tilt=(0, 0, 0)):
        """A node of its own in Godot, for a part that moves. pivot is its origin. Build the parts
        flat; tilt (degrees) turns them about the pivot and becomes the node's rotation."""
        turn = Matrix.Rotation(math.radians(tilt[2]), 4, "Z") @ Matrix.Rotation(math.radians(tilt[1]), 4, "Y") @ \
            Matrix.Rotation(math.radians(tilt[0]), 4, "X")
        self.groups[name] = Matrix.Translation(pivot) @ turn

    def _place(self, group):
        """Flat build position to resting position."""
        m = self.groups[group]
        return m @ Matrix.Translation(-m.translation)

    def add(self, name, bm, mat, group=None, ends=None, bevel=0.0, segments=2, grain=None, uv_done=False,
            smooth=40.0):
        if any(o.name == name for o in self.parts):
            sys.exit(f"two parts are named {name}")
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        me.materials.append(self.material(mat))
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        if bevel:
            b = ob.modifiers.new("bevel", "BEVEL")
            b.width, b.segments, b.limit_method, b.angle_limit = bevel, segments, "ANGLE", math.radians(40)
            b.harden_normals = False
            bpy.ops.object.modifier_apply(modifier=b.name)
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth))
        # The operator can leave its result in a modifier, and merging would drop that.
        for mod in list(ob.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
        ob.select_set(False)
        if not uv_done:
            self._box_uv(ob, mat, grain)
        ob["mat"], ob["group"] = mat, group or ""
        if group:
            if group not in self.groups:
                sys.exit(f"{name}: no group {group}, call kit.group first")
            me.transform(self._place(group))
            ends = [self._place(group) @ Vector(e) for e in ends] if ends else None
        if ends:
            ob["ends"] = [c for e in ends for c in e]
        self.parts.append(ob)
        return ob

    def _box_uv(self, ob, mat, grain):
        t = self.tile.get(mat, 0.5)
        off = (self.rng.random(), self.rng.random())  # neighbouring parts must not share a grain line
        g = AXES.get(grain, None)
        uv = ob.data.uv_layers.new(name="UVMap").data
        for p in ob.data.polygons:
            n = [abs(c) for c in p.normal]
            drop = n.index(max(n))
            u, v = [a for a in (0, 1, 2) if a != drop]
            if g == v:
                u, v = v, u
            for li in p.loop_indices:
                c = ob.data.vertices[ob.data.loops[li].vertex_index].co
                uv[li].uv = (c[u] / t + off[0], c[v] / t + off[1])

    # ---- part shapes

    def box(self, name, size, at, mat, bevel=0.006, taper=1.0, rot=(0, 0, 0), **kw):
        """Box centred on at. taper scales the bottom face, for legs."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            k = taper if v.co.z < 0 else 1
            v.co = Vector((v.co.x * size[0] * k, v.co.y * size[1] * k, v.co.z * size[2]))
        q = Matrix.Translation(at) @ Matrix.Rotation(math.radians(rot[2]), 4, "Z") @ \
            Matrix.Rotation(math.radians(rot[1]), 4, "Y") @ Matrix.Rotation(math.radians(rot[0]), 4, "X")
        bm.transform(q)
        return self.add(name, bm, mat, bevel=bevel, **kw)

    def slab(self, name, outline, z0, z1, mat, bevel=0.008, **kw):
        """Board cut from a closed 2D outline. The grain follows the edge all the way round."""
        return self.loft(name, [[(p[0], p[1], z) for p in outline] for z in (z0, z1)], mat, bevel=bevel, **kw)

    def loft(self, name, rings, mat, smooth=40.0, **kw):
        """Skin over closed loops with equal point counts, capped at both ends. For bags and bodies."""
        bm = bmesh.new()
        vs = [[bm.verts.new(p) for p in r] for r in rings]
        n = len(rings[0])
        uvl = bm.loops.layers.uv.new("UVMap")
        t = self.tile.get(mat, 0.5)
        u = [0.0]
        widest = max(rings, key=lambda r: sum((Vector(r[i]) - Vector(r[i - 1])).length for i in range(n)))
        for i in range(n):
            u.append(u[-1] + (Vector(widest[(i + 1) % n]) - Vector(widest[i])).length / t)
        # A whole number of repeats round the loop hides the seam.
        k = max(1, round(u[-1])) / u[-1]
        u = [x * k for x in u]
        v = self.rng.random()
        cap = (1, 0) if kw.get("grain") == "y" else (0, 1)
        for a, b, ra, rb in zip(vs, vs[1:], rings, rings[1:]):
            dv = sum((Vector(p) - Vector(q)).length for p, q in zip(ra, rb)) / n / t
            for i in range(n):
                j = (i + 1) % n
                f = bm.faces.new((a[i], a[j], b[j], b[i]))
                for lp, co in zip(f.loops, ((u[i], v), (u[i + 1], v), (u[i + 1], v + dv), (u[i], v + dv))):
                    lp[uvl].uv = co
            v += dv
        for ring, pts in ((vs[0], rings[0]), (vs[-1], rings[-1])):
            f = bm.faces.new(ring)
            for lp, p in zip(f.loops, pts):
                lp[uvl].uv = (p[cap[0]] / t, p[cap[1]] / t + v)
        return self.add(name, bm, mat, uv_done=True, smooth=smooth, **kw)

    def lathe(self, name, profile, at, mat, axis=(0, 0, 1), segs=20, smooth=40.0, **kw):
        """Turn (radius, height) points round axis. Start and end at radius 0 for a solid part, or
        end on the start point for a ring or a pipe with a bore. Give wood a grain axis: it then looks
        cut from a block, where wrapped grain would crowd round a thin handle."""
        bm = bmesh.new()
        uvl, t = bm.loops.layers.uv.new("UVMap"), self.tile.get(mat, 0.5)
        loop = (Vector(profile[0]) - Vector(profile[-1])).length < 1e-6
        prof = profile[:-1] if loop else profile
        rows = []
        for r, h in prof:
            if r < 1e-6:
                rows.append([bm.verts.new((0, 0, h))] * segs)
            else:
                rows.append([bm.verts.new((r * math.cos(2 * math.pi * i / segs),
                                           r * math.sin(2 * math.pi * i / segs), h)) for i in range(segs)])
        rmax = max(r for r, _ in prof)
        around = max(1, round(2 * math.pi * rmax / t))
        v = self.rng.random()
        pairs = list(zip(range(len(prof)), range(1, len(prof))))
        if loop:
            pairs.append((len(prof) - 1, 0))
        for a, b in pairs:
            dv = (Vector(prof[a]) - Vector(prof[b])).length / t
            for i in range(segs):
                j = (i + 1) % segs
                quad = [(rows[a][i], i, v), (rows[a][j], i + 1, v), (rows[b][j], i + 1, v + dv), (rows[b][i], i, v + dv)]
                seen, corners = set(), []
                for c in quad:
                    if c[0] not in seen:
                        seen.add(c[0])
                        corners.append(c)
                if len(corners) < 3:
                    continue
                f = bm.faces.new([c[0] for c in corners])
                for lp, (_, k, vv) in zip(f.loops, corners):
                    # U runs along the axis, so wood grain follows a turned handle.
                    lp[uvl].uv = (vv, k / segs * around)
            v += dv
        bm.transform(Matrix.Translation(at) @ Vector((0, 0, 1)).rotation_difference(Vector(axis)).to_matrix().to_4x4())
        if kw.get("grain"):
            bm.loops.layers.uv.remove(uvl)
        return self.add(name, bm, mat, uv_done=not kw.get("grain"), smooth=smooth, **kw)

    def sweep(self, name, path, mat, radius=None, size=None, segs=10, up=(0, 0, 1), samples=None, **kw):
        """Tube (radius) or flat strap (size = width, thickness) along a 3D path. The audit checks that
        both ends reach another part."""
        pts = resample(path, samples) if samples else [Vector(p) for p in path]
        if size:
            w, h = size[0] / 2, size[1] / 2
            c = min(w, h) * 0.5
            section = [(-w + c, -h), (w - c, -h), (w, -h + c), (w, h - c), (w - c, h), (-w + c, h), (-w, h - c), (-w, -h + c)]
        else:
            section = [(radius * math.cos(2 * math.pi * i / segs), radius * math.sin(2 * math.pi * i / segs)) for i in range(segs)]
        rings, side = [], None
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            if side is None:
                ref = Vector(up) if abs(d.dot(Vector(up))) < 0.95 else Vector((1, 0, 0))
                side = d.cross(ref).normalized()
            else:
                side = (side - d * side.dot(d)).normalized()  # carry the frame along so it never twists
            nrm = side.cross(d)
            rings.append([p + side * a + nrm * b for a, b in section])
        return self.loft(name, rings, mat, ends=(tuple(pts[0]), tuple(pts[-1])), **kw)

    def stud(self, name, at, mat, r=0.008, h=0.005, axis=(0, 0, 1), sink=0.003, segs=10, **kw):
        """Domed nail or rivet head, sunk a little into the surface at `at`."""
        prof = [(0, -sink), (r, -sink), (r, h * 0.15), (r * 0.75, h * 0.72), (r * 0.35, h * 0.96), (0, h)]
        return self.lathe(name, prof, at, mat, axis=axis, segs=segs, smooth=80, **kw)

    # ---- checks

    def audit(self, budget, touch=0.0015):
        """Closed meshes, no floating parts, no strap or hose that ends in the air, no two faces
        fighting for the same plane, and the triangle budget."""
        fails, trees, tris, bms = [], {}, {}, {}
        for o in self.parts:
            bm = bmesh.new()
            bm.from_mesh(o.data)
            bmesh.ops.triangulate(bm, faces=bm.faces)
            tris[o.name] = len(bm.faces)
            bad = sum(1 for e in bm.edges if not e.is_manifold)
            if bad:
                fails.append(f"hole: {o.name} has {bad} open or non-manifold edges")
            elif bm.calc_volume(signed=True) <= 0:
                fails.append(f"inside out: {o.name}")
            trees[o.name], bms[o.name] = BVHTree.FromBMesh(bm), bm

        def near(name, p):
            hit = trees[name].find_nearest(p)
            return hit if hit[0] is not None else (None, None, None, 1e9)

        def reaches(name, p, tol):
            loc, nrm, _, d = near(name, p)
            return d <= tol or (loc is not None and (p - loc).dot(nrm) < 0)

        links = {o.name: set() for o in self.parts}
        for i, a in enumerate(self.parts):
            for b in self.parts[i + 1:]:
                x, y = a.name, b.name
                if trees[x].overlap(trees[y]) or any(near(y, v.co)[3] < touch for v in bms[x].verts) \
                        or any(near(x, v.co)[3] < touch for v in bms[y].verts):
                    links[x].add(y)
                    links[y].add(x)
        seen = {n for n in links if min(v.co.z for v in bms[n].verts) < 0.002}
        if not seen:
            fails.append("nothing touches the ground at z=0")
        stack = list(seen)
        while stack:
            for m in links[stack.pop()] - seen:
                seen.add(m)
                stack.append(m)
        fails += [f"floating: {n}" for n in links if n not in seen]

        for o in self.parts:
            if "ends" in o:
                e = list(o["ends"])
                for which, p in (("start", Vector(e[:3])), ("end", Vector(e[3:]))):
                    if not any(reaches(q.name, p, 0.004) for q in self.parts if q is not o):
                        fails.append(f"leads nowhere: the {which} of {o.name} at {tuple(round(c, 3) for c in p)}")

        flicker = set()
        for o in self.parts:
            for f in bms[o.name].faces:
                if f.calc_area() < 2e-5:
                    continue
                c = f.calc_center_median()
                for q in links[o.name]:
                    loc, nrm, _, d = near(q, c)
                    if d < 0.0002 and nrm.dot(f.normal) > 0.999:
                        flicker.add(tuple(sorted((o.name, q))))
        fails += [f"faces share a plane: {a} and {b}" for a, b in sorted(flicker)]

        total = sum(tris.values())
        if total > budget:
            top = sorted(tris.items(), key=lambda kv: -kv[1])[:5]
            fails.append(f"{total} triangles, budget {budget}; largest: {top}")
        for bm in bms.values():
            bm.free()
        return {"parts": len(self.parts), "triangles": total, "budget": budget, "fails": fails, "by_part": tris}

    # ---- UV2 mask and export

    def _bake_mask(self, out, size):
        sc = bpy.context.scene
        bpy.ops.object.select_all(action="DESELECT")
        for o in self.parts:
            o.data.uv_layers.new(name="Mask")
            o.data.uv_layers["Mask"].active = True
            o.select_set(True)
        bpy.context.view_layer.objects.active = self.parts[0]
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.003, area_weight=0.0)
        bpy.ops.object.mode_set(mode="OBJECT")

        img = bpy.data.images.new("mask", size, size, alpha=False)
        img.colorspace_settings.name = "Non-Color"
        baker = bpy.data.materials.new("_bake")
        baker.use_nodes = True
        nt = baker.node_tree
        nt.nodes.clear()
        out_n, emit = nt.nodes.new("ShaderNodeOutputMaterial"), nt.nodes.new("ShaderNodeEmission")
        comb = nt.nodes.new("ShaderNodeCombineColor")
        ao, cav = nt.nodes.new("ShaderNodeAmbientOcclusion"), nt.nodes.new("ShaderNodeAmbientOcclusion")
        ao.samples = cav.samples = 16
        ao.inputs["Distance"].default_value, cav.inputs["Distance"].default_value = 0.25, 0.02
        # Edge wear: how far a bevelled normal turns away from the surface's own.
        bev, geo, dot = nt.nodes.new("ShaderNodeBevel"), nt.nodes.new("ShaderNodeNewGeometry"), nt.nodes.new("ShaderNodeVectorMath")
        bev.samples, bev.inputs["Radius"].default_value, dot.operation = 8, 0.008, "DOT_PRODUCT"
        edge, crev = nt.nodes.new("ShaderNodeMapRange"), nt.nodes.new("ShaderNodeMapRange")
        for n, lo, hi in ((edge, 1.0, 0.86), (crev, 0.85, 0.25)):
            n.inputs["From Min"].default_value, n.inputs["From Max"].default_value = lo, hi
        ln = nt.links.new
        ln(bev.outputs[0], dot.inputs[0]); ln(geo.outputs["Normal"], dot.inputs[1])
        ln(dot.outputs["Value"], edge.inputs["Value"]); ln(cav.outputs["AO"], crev.inputs["Value"])
        ln(ao.outputs["AO"], comb.inputs[0]); ln(edge.outputs[0], comb.inputs[1]); ln(crev.outputs[0], comb.inputs[2])
        ln(comb.outputs[0], emit.inputs["Color"]); ln(emit.outputs[0], out_n.inputs["Surface"])
        target = nt.nodes.new("ShaderNodeTexImage")
        target.image = img
        nt.nodes.active = target
        for o in self.parts:
            o.data.materials[0] = baker

        # The floor darkens the underside, as it will in the game.
        bpy.ops.mesh.primitive_plane_add(size=6, location=(0, 0, -0.001))
        floor = bpy.context.object
        floor.select_set(False)
        for o in self.parts:
            o.select_set(True)
        bpy.context.view_layer.objects.active = self.parts[0]
        sc.render.engine = "CYCLES"
        sc.cycles.samples, sc.cycles.use_denoising = 24, False
        sc.render.bake.margin = 6
        bpy.ops.object.bake(type="EMIT")
        bpy.data.objects.remove(floor)
        for o in self.parts:
            o.data.materials[0] = self.material(o["mat"])
            o.data.uv_layers["UVMap"].active = True
            o.data.uv_layers["UVMap"].active_render = True
        img.filepath_raw, img.file_format = str(out / f"{self.name}_mask.png"), "PNG"
        img.save()

    def finish(self, out_dir, budget=8000, mask=1024):
        out = Path(out_dir)
        out.mkdir(parents=True, exist_ok=True)
        report = self.audit(budget)
        (out / f"{self.name}_audit.json").write_text(json.dumps(report, indent=1))
        print(f"AUDIT {self.name}: {report['parts']} parts, {report['triangles']} of {budget} triangles")
        for f in report["fails"]:
            print("  FAIL", f)
        bpy.ops.wm.save_as_mainfile(filepath=str(out / f"{self.name}.blend"))  # parts still separate
        if report["fails"]:
            sys.exit(1)
        self._bake_mask(out, mask)

        root = bpy.data.objects.new(self.name, None)
        bpy.context.scene.collection.objects.link(root)
        nodes = {"": root}
        for g, place in self.groups.items():
            nodes[g] = bpy.data.objects.new(g, None)
            bpy.context.scene.collection.objects.link(nodes[g])
            nodes[g].parent, nodes[g].matrix_basis = root, place
        # Sort first: joining deletes the parts it merges.
        sets = {}
        for o in self.parts:
            sets.setdefault(o["group"], {}).setdefault(o["mat"], []).append(o)
        for g, node in nodes.items():
            for mat, obs in sorted(sets.get(g, {}).items()):
                bpy.ops.object.select_all(action="DESELECT")
                for o in obs:
                    o.select_set(True)
                bpy.context.view_layer.objects.active = obs[0]
                if len(obs) > 1:
                    bpy.ops.object.join()
                j = bpy.context.view_layer.objects.active
                j.name = j.data.name = f"{g or 'Body'}_{mat}"
                j.data.transform(self.groups[g].inverted() if g else Matrix())
                j.parent = node
        bpy.ops.object.select_all(action="SELECT")
        # Godot applies its own materials by name, so the GLB carries none of the textures.
        for m in bpy.data.materials:
            m.use_nodes = False
        bpy.ops.export_scene.gltf(filepath=str(out / f"{self.name}.glb"), use_selection=True, export_apply=True,
                                  export_yup=True, export_image_format="NONE")
        print("DONE", out / f"{self.name}.glb")

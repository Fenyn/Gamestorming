"""Build chest.glb, ladder.glb and ladder_top.glb from scratch (Blender 4.x/5.x, headless).

    blender -b --factory-startup --python tools/art/build_props.py [-- --blend out.blend] [--only a.glb,b.glb]

Measurements and atlas regions come from prop_layout.py, the same table draw_prop_textures.py
paints from; run that first so props_atlas.png is current. Faces are written in Godot axes
(+Y up, front -Z) and turned into Blender axes (+Z up) on the way in; the glTF exporter's
+Y-up conversion turns them back. Faces nobody can see (chest bottom, rail feet on the floor,
band and clasp backs inside the chest, rung ends inside the rails) are not built.
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).parent))
import prop_layout as L  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "assets" / "models" / "props"
ATLAS = OUT_DIR / "props_atlas.png"
AW, AH = L.ATLAS_SIZE


def to_blender(p):
    x, y, z = p
    return Vector((x, -z, y))


class MeshBuilder:
    """Collects faces as (Godot points, atlas pixel UVs, outward hint) and makes one mesh."""

    def __init__(self, name):
        self.name = name
        self.faces = []

    def face(self, pts, uvs, outward, mat=0):
        pts = [Vector(p) for p in pts]
        n = Vector((0, 0, 0))
        for a, b in zip(pts, pts[1:] + pts[:1]):
            n += a.cross(b)
        if n.dot(Vector(outward)) < 0:
            pts, uvs = pts[::-1], uvs[::-1]
        self.faces.append((pts, uvs, mat))

    def build(self, *materials):
        mesh = bpy.data.meshes.new(self.name)
        bm = bmesh.new()
        uv = bm.loops.layers.uv.new("UVMap")
        used = sorted({m for _, _, m in self.faces})
        for pts, uvs, mat in self.faces:
            f = bm.faces.new([bm.verts.new(to_blender(p)) for p in pts])
            f.material_index = used.index(mat)
            for loop, (u, v) in zip(f.loops, uvs):
                loop[uv].uv = (u / AW, 1.0 - v / AH)
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
        bm.to_mesh(mesh)
        bm.free()
        for p in mesh.polygons:
            p.use_smooth = False
        for m in used:
            mesh.materials.append(materials[m])
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj


def region_uv(name, fu, fv):
    """Pixel coords inside a region from fractions across (fu) and down (fv)."""
    x, y, w, h = L.REGIONS[name]
    return (x + fu * w, y + fv * h)


def rect(b, name, corners, fus, fvs, outward):
    b.face(corners, [region_uv(name, u, v) for u, v in zip(fus, fvs)], outward)


def newell(pts):
    n = Vector((0, 0, 0))
    for a, c in zip(pts, pts[1:] + pts[:1]):
        n += Vector(a).cross(Vector(c))
    return n.normalized()


def swatch(b, pts, name, outward, origin=None, mat=0):
    """Map a planar face onto a region at 64 texels per metre, world aligned: texel rows run
    down the face (toward +Z on a level face). Without an origin the face's own top-left corner
    sits on the region's top-left corner. A face larger than its region is a build error."""
    n = newell(pts)
    if n.dot(Vector(outward)) < 0:
        n = -n
    down = Vector((0, -1, 0)) if abs(n.y) < 0.9 else Vector((0, 0, 1))
    down = (down - n * down.dot(n)).normalized()
    u = down.cross(n).normalized() if abs(n.y) < 0.9 else Vector((1, 0, 0))
    proj = [(Vector(p).dot(u), Vector(p).dot(down)) for p in pts]
    if origin is None:
        a0, c0 = min(a for a, _ in proj), min(c for _, c in proj)
    else:
        a0, c0 = Vector(origin).dot(u), Vector(origin).dot(down)
    x, y, w, h = L.REGIONS[name]
    uvs = []
    for a, c in proj:
        pu, pv = (a - a0) * L.PPM, (c - c0) * L.PPM
        if pu < -0.6 or pv < -0.6 or pu > w + 0.6 or pv > h + 0.6:
            raise ValueError(f"{b.name}: face runs off region {name} ({pu:.1f}, {pv:.1f} of {w} x {h})")
        uvs.append((x + min(max(pu, 0), w), y + min(max(pv, 0), h)))
    b.face(pts, uvs, outward, mat)


def box(b, lo, hi, name, skip=(), names=None, origins=None):
    """Axis box; skip lists hidden faces by '-x', '+x', '-y', '+y', '-z', '+z'."""
    (x0, y0, z0), (x1, y1, z1) = lo, hi
    faces = {
        "-x": [(x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0)],
        "+x": [(x1, y0, z0), (x1, y0, z1), (x1, y1, z1), (x1, y1, z0)],
        "-y": [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)],
        "+y": [(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)],
        "-z": [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)],
        "+z": [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)],
    }
    axes = {"x": 0, "y": 1, "z": 2}
    for key, pts in faces.items():
        if key in skip:
            continue
        out = [0, 0, 0]
        out[axes[key[1]]] = 1 if key[0] == "+" else -1
        swatch(b, pts, (names or {}).get(key, name), out, (origins or {}).get(key))


def oriented_box(b, centre_a, centre_b, side, up, half, name, skip_ends=(True, True)):
    """A bar from centre_a to centre_b with a square section of half-width half; side and up
    span the section. Ends listed in skip_ends are hidden inside what they join."""
    a, c = Vector(centre_a), Vector(centre_b)
    s, t = Vector(side).normalized() * half, Vector(up).normalized() * half
    ring = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    pa = [a + s * i + t * j for i, j in ring]
    pb = [c + s * i + t * j for i, j in ring]
    for k in range(4):
        q = [pa[k], pa[(k + 1) % 4], pb[(k + 1) % 4], pb[k]]
        mid = (q[0] + q[1]) / 2 - a
        swatch(b, [tuple(v) for v in q], name, tuple(mid))
    axis = c - a
    if not skip_ends[0]:
        swatch(b, [tuple(v) for v in pa], name, tuple(-axis))
    if not skip_ends[1]:
        swatch(b, [tuple(v) for v in pb], name, tuple(axis))


def loop_quads(b, loop_a, loop_b, name, outward_of, closed=True, mat=0):
    """Quads between two point loops of equal length; outward_of(quad) gives each hint."""
    n = len(loop_a)
    for k in range(n if closed else n - 1):
        q = [loop_a[k], loop_a[(k + 1) % n], loop_b[(k + 1) % n], loop_b[k]]
        swatch(b, q, name, outward_of(q), mat=mat)


def centre_of(pts):
    return sum((Vector(p) for p in pts), Vector()) / len(pts)


# --- chest -----------------------------------------------------------------------------

def offset_path(path, d):
    """Offset an open (z, y) polyline by d along its outward side (left of travel), mitred."""
    def nrm(a, b):
        dz, dy = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(dz, dy)
        return (-dy / ln, dz / ln)
    segs = list(zip(path, path[1:]))
    norms = [nrm(a, b) for a, b in segs]
    out = []
    for i, p in enumerate(path):
        if i == 0 or i == len(path) - 1:
            n = norms[0] if i == 0 else norms[-1]
            out.append((p[0] + n[0] * d, p[1] + n[1] * d))
            continue
        n1, n2 = norms[i - 1], norms[i]
        m = (n1[0] + n2[0], n1[1] + n2[1])
        ml = math.hypot(*m)
        m = (m[0] / ml, m[1] / ml)
        k = d / (m[0] * n1[0] + m[1] * n1[1])
        out.append((p[0] + m[0] * k, p[1] + m[1] * k))
    return out


def build_chest(mat):
    b = MeshBuilder("Chest")
    bw, bd, bh = L.BODY_W / 2, L.BODY_D / 2, L.BODY_H
    # Body: four sides; the top is under the lid and the bottom on the floor.
    rect(b, "body_front", [(-bw, 0, -bd), (bw, 0, -bd), (bw, bh, -bd), (-bw, bh, -bd)],
         [1, 0, 0, 1], [1, 1, 0, 0], (0, 0, -1))
    rect(b, "body_front", [(-bw, 0, bd), (bw, 0, bd), (bw, bh, bd), (-bw, bh, bd)],
         [0, 1, 1, 0], [1, 1, 0, 0], (0, 0, 1))
    for sx in (-1, 1):
        rect(b, "body_side", [(sx * bw, 0, -bd), (sx * bw, 0, bd), (sx * bw, bh, bd), (sx * bw, bh, -bd)],
             [0, 1, 1, 0], [1, 1, 0, 0], (sx, 0, 0))

    # Lid: five boards around the bevelled profile, iron end plates, and an underside.
    lw = L.LID_W / 2
    prof = L.lid_profile()
    x, y, w, h = L.REGIONS["lid"]
    for k, ((z0, y0), (z1, y1)) in enumerate(zip(prof, prof[1:])):
        out = (0, z1 - z0, -(y1 - y0))  # left of travel in (z, y) is outward
        b.face([(-lw, y0, z0), (lw, y0, z0), (lw, y1, z1), (-lw, y1, z1)],
               [(x, y + L.LID_ROWS[k]), (x + w, y + L.LID_ROWS[k]),
                (x + w, y + L.LID_ROWS[k + 1]), (x, y + L.LID_ROWS[k + 1])], out)
    cx, cy, cw, ch = L.REGIONS["lid_cap"]
    for sx in (-1, 1):
        pts = [(sx * lw, py, pz) for pz, py in prof]
        uvs = [(cx + (pz + L.LID_D / 2) / L.LID_D * cw, cy + (L.LID_TOP - py) / (L.LID_TOP - L.BODY_H) * ch)
               for pz, py in prof]
        b.face(pts, uvs, (sx, 0, 0))
    ld = L.LID_D / 2
    line = (x + 1, y + 0.5)
    b.face([(-lw, bh, -ld), (lw, bh, -ld), (lw, bh, ld), (-lw, bh, ld)], [line] * 4, (0, -1, 0))

    # Bands: the outer path up the front strap, over the lid and down the back, plus the two
    # side walls down to an inner path BAND_T inside the chest.
    outer = L.band_profile()
    inner = offset_path(outer, -L.BAND_T)
    rows = L.BAND_ROWS
    bx, by, bwid, _ = L.REGIONS["band"]
    sx_, sy_, swid, _ = L.REGIONS["band_side"]
    hw = L.BAND_W / 2
    for c in (-L.BAND_X, L.BAND_X):
        for k in range(len(outer) - 1):
            (z0, y0), (z1, y1) = outer[k], outer[k + 1]
            (iz0, iy0), (iz1, iy1) = inner[k], inner[k + 1]
            nz, ny = -(y1 - y0), (z1 - z0)  # left of travel in (z, y) is outward
            b.face([(c - hw, y0, z0), (c + hw, y0, z0), (c + hw, y1, z1), (c - hw, y1, z1)],
                   [(bx, by + rows[k]), (bx + bwid, by + rows[k]), (bx + bwid, by + rows[k + 1]), (bx, by + rows[k + 1])],
                   (0, ny, nz))
            for side in (-1, 1):
                sxp = c + side * hw
                b.face([(sxp, y0, z0), (sxp, y1, z1), (sxp, iy1, iz1), (sxp, iy0, iz0)],
                       [(sx_, sy_ + rows[k]), (sx_, sy_ + rows[k + 1]), (sx_ + swid, sy_ + rows[k + 1]), (sx_ + swid, sy_ + rows[k])],
                       (side, 0, 0))

    # Clasp: a hasp plate over the lid seam; its back sits inside the body and lid.
    cw2 = L.CLASP_W / 2
    (y0, y1), (zf, zb) = L.CLASP_Y, L.CLASP_Z
    rect(b, "clasp", [(-cw2, y0, zf), (cw2, y0, zf), (cw2, y1, zf), (-cw2, y1, zf)],
         [1, 0, 0, 1], [1, 1, 0, 0], (0, 0, -1))
    for sx in (-1, 1):
        rect(b, "clasp_edge", [(sx * cw2, y0, zf), (sx * cw2, y0, zb), (sx * cw2, y1, zb), (sx * cw2, y1, zf)],
             [0, 1, 1, 0], [1, 1, 0, 0], (sx, 0, 0))
    for yy, sy in ((y0, -1), (y1, 1)):
        rect(b, "clasp_edge", [(-cw2, yy, zf), (cw2, yy, zf), (cw2, yy, zb), (-cw2, yy, zb)],
             [0, 0, 1, 1], [0, 1, 1, 0], (0, sy, 0))
    return b.build(mat)


# --- ladders ---------------------------------------------------------------------------

class Turned:
    """Passes faces to a builder after a turn about X and a move, for a part built in place."""

    def __init__(self, b, deg, pivot, to):
        self.b, self.name, self.pivot, self.to = b, b.name, Vector(pivot), Vector(to)
        self.c, self.s = math.cos(math.radians(deg)), math.sin(math.radians(deg))

    def turn(self, v):
        return Vector((v[0], v[1] * self.c - v[2] * self.s, v[1] * self.s + v[2] * self.c))

    def face(self, pts, uvs, outward, mat=0):
        self.b.face([self.turn(Vector(p) - self.pivot) + self.to for p in pts], uvs, self.turn(outward), mat)


def build_chest_open(mat):
    """The chest after looting: lid up, empty inside. The outside faces are the closed chest's own,
    with the same regions, so the two swap on one spot."""
    b = MeshBuilder("ChestOpen")
    bw, bd, bh, t = L.BODY_W / 2, L.BODY_D / 2, L.BODY_H, L.OPEN_WALL
    fy = L.OPEN_FLOOR_Y
    for z, us in ((-bd, [1, 0, 0, 1]), (bd, [0, 1, 1, 0])):
        rect(b, "body_front", [(-bw, 0, z), (bw, 0, z), (bw, bh, z), (-bw, bh, z)], us, [1, 1, 0, 0], (0, 0, z))
    for sx in (-1, 1):
        rect(b, "body_side", [(sx * bw, 0, -bd), (sx * bw, 0, bd), (sx * bw, bh, bd), (sx * bw, bh, -bd)],
             [0, 1, 1, 0], [1, 1, 0, 0], (sx, 0, 0))
    # Inside: four walls and the floor, then the rim round the top.
    iw, idp = bw - t, bd - t
    for z in (-idp, idp):
        swatch(b, [(-iw, fy, z), (iw, fy, z), (iw, bh, z), (-iw, bh, z)], "in_side", (0, 0, -z))
    for sx in (-1, 1):
        swatch(b, [(sx * iw, fy, -idp), (sx * iw, fy, idp), (sx * iw, bh, idp), (sx * iw, bh, -idp)], "in_side", (-sx, 0, 0))
    swatch(b, [(-iw, fy, -idp), (iw, fy, -idp), (iw, fy, idp), (-iw, fy, idp)], "in_side", (0, 1, 0))
    for z0, z1 in ((-bd, -idp), (idp, bd)):
        swatch(b, [(-bw, bh, z0), (bw, bh, z0), (bw, bh, z1), (-bw, bh, z1)], "rim", (0, 1, 0))
    for x0, x1 in ((-bw, -iw), (iw, bw)):
        rect(b, "rim", [(x0, bh, -idp), (x1, bh, -idp), (x1, bh, idp), (x0, bh, idp)],
             [0, 0, 0.6, 0.6], [0, 1, 1, 0], (0, 1, 0))
    # Straps on the body: front and back, capped level with the rim.
    bx, by, bwid, _ = L.REGIONS["band"]
    sx_, sy_, swid, _ = L.REGIONS["band_side"]
    rows, hw = L.BAND_ROWS, L.BAND_W / 2
    top = rows[0] + bh * L.PPM
    for c in (-L.BAND_X, L.BAND_X):
        for zo, zi in ((-L.BAND_OUT, -bd), (L.BAND_OUT, bd)):
            b.face([(c - hw, 0, zo), (c + hw, 0, zo), (c + hw, bh, zo), (c - hw, bh, zo)],
                   [(bx, by), (bx + bwid, by), (bx + bwid, by + top), (bx, by + top)], (0, 0, zo))
            b.face([(c - hw, bh, zo), (c + hw, bh, zo), (c + hw, bh, zi), (c - hw, bh, zi)],
                   [(bx, by + 1), (bx + bwid, by + 1), (bx + bwid, by + 2), (bx, by + 2)], (0, 1, 0))
            for side in (-1, 1):
                x = c + side * hw
                b.face([(x, 0, zo), (x, bh, zo), (x, bh, zi), (x, 0, zi)],
                       [(sx_, sy_), (sx_, sy_ + top), (sx_ + swid, sy_ + top), (sx_ + swid, sy_)], (side, 0, 0))
    # Lock plate, the part of the clasp below the seam.
    cw2, (y0, y1), (zf, zb) = L.CLASP_W / 2, L.CLASP_Y, L.CLASP_Z
    cut = (y1 - bh) / (y1 - y0)
    rect(b, "clasp", [(-cw2, y0, zf), (cw2, y0, zf), (cw2, bh, zf), (-cw2, bh, zf)], [1, 0, 0, 1], [1, 1, cut, cut], (0, 0, -1))
    for sx in (-1, 1):
        rect(b, "clasp_edge", [(sx * cw2, y0, zf), (sx * cw2, y0, zb), (sx * cw2, bh, zb), (sx * cw2, bh, zf)],
             [0, 1, 1, 0], [1, 1, cut, cut], (sx, 0, 0))
    rect(b, "clasp_edge", [(-cw2, bh, zf), (cw2, bh, zf), (cw2, bh, zb), (-cw2, bh, zb)], [0, 0, 1, 1], [0, 1, 1, 0], (0, 1, 0))
    build_open_lid(b)
    return b.build(mat)


def build_open_lid(b):
    """The closed lid turned up about its back lower edge. Turning a point (y, z) by +a about X
    sends -Z (the lid's front) up."""
    prof, ld, bh, t = L.lid_profile(), L.LID_D / 2, L.BODY_H, L.OPEN_WALL
    deg = 90.0 + L.OPEN_LEAN_DEG
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    band = L.band_profile()
    # How far back the turned lid reaches from its hinge, straps included.
    back = max((y - bh) * s + (z - ld) * c for z, y in list(prof) + band[1:5])
    low = min((y - bh) * c - (z - ld) * s for z, y in prof)
    lid = Turned(b, deg, (0, bh, ld), (0, bh - low, L.OPEN_BACK_Z - back))
    lw = L.LID_W / 2
    x, y, w, _ = L.REGIONS["lid"]
    for k, ((z0, y0), (z1, y1)) in enumerate(zip(prof, prof[1:])):
        lid.face([(-lw, y0, z0), (lw, y0, z0), (lw, y1, z1), (-lw, y1, z1)],
                 [(x, y + L.LID_ROWS[k]), (x + w, y + L.LID_ROWS[k]), (x + w, y + L.LID_ROWS[k + 1]), (x, y + L.LID_ROWS[k + 1])],
                 (0, z1 - z0, -(y1 - y0)))
    cx, cy, cw, ch = L.REGIONS["lid_cap"]
    for sx in (-1, 1):
        lid.face([(sx * lw, py, pz) for pz, py in prof],
                 [(cx + (pz + ld) / L.LID_D * cw, cy + (L.LID_TOP - py) / (L.LID_TOP - bh) * ch) for pz, py in prof], (sx, 0, 0))
    # Hollow underside: the rim, four short walls and the boards of the top seen from inside.
    iw, idp, deep = lw - t, ld - t, L.LID_SIDE_TOP
    for z0, z1 in ((-ld, -idp), (idp, ld)):
        rect(lid, "rim", [(-lw, bh, z0), (lw, bh, z0), (lw, bh, z1), (-lw, bh, z1)], [0, 1, 1, 0], [0, 0, 1, 1], (0, -1, 0))
    for x0, x1 in ((-lw, -iw), (iw, lw)):
        rect(lid, "rim", [(x0, bh, -idp), (x1, bh, -idp), (x1, bh, idp), (x0, bh, idp)], [0, 0, 0.6, 0.6], [0, 1, 1, 0], (0, -1, 0))
    for z in (-idp, idp):
        rect(lid, "in_wide", [(-iw, bh, z), (iw, bh, z), (iw, deep, z), (-iw, deep, z)], [0, 0.94, 0.94, 0], [0, 0, 0.2, 0.2], (0, 0, -z))
    for sx in (-1, 1):
        rect(lid, "in_wide", [(sx * iw, bh, -idp), (sx * iw, bh, idp), (sx * iw, deep, idp), (sx * iw, deep, -idp)],
             [0, 0.55, 0.55, 0], [0, 0, 0.2, 0.2], (-sx, 0, 0))
    rect(lid, "in_wide", [(-iw, deep, -idp), (iw, deep, -idp), (iw, deep, idp), (-iw, deep, idp)], [0, 0.94, 0.94, 0], [0, 0, 0.87, 0.87], (0, -1, 0))
    # Straps over the lid.
    inner = offset_path(band, -L.BAND_T)
    band = [(z, max(y, bh)) for z, y in band]
    inner = [(z, max(y, bh)) for z, y in inner]
    rows = list(L.BAND_ROWS)
    rows[0] += round(bh * L.PPM)
    rows[-1] -= round(bh * L.PPM)
    bx, by, bwid, _ = L.REGIONS["band"]
    sx_, sy_, swid, _ = L.REGIONS["band_side"]
    hw = L.BAND_W / 2
    for c0 in (-L.BAND_X, L.BAND_X):
        for k in range(len(band) - 1):
            (z0, y0), (z1, y1) = band[k], band[k + 1]
            (iz0, iy0), (iz1, iy1) = inner[k], inner[k + 1]
            lid.face([(c0 - hw, y0, z0), (c0 + hw, y0, z0), (c0 + hw, y1, z1), (c0 - hw, y1, z1)],
                     [(bx, by + rows[k]), (bx + bwid, by + rows[k]), (bx + bwid, by + rows[k + 1]), (bx, by + rows[k + 1])],
                     (0, z1 - z0, -(y1 - y0)))
            for side in (-1, 1):
                sxp = c0 + side * hw
                lid.face([(sxp, y0, z0), (sxp, y1, z1), (sxp, iy1, iz1), (sxp, iy0, iz0)],
                         [(sx_, sy_ + rows[k]), (sx_, sy_ + rows[k + 1]), (sx_ + swid, sy_ + rows[k + 1]), (sx_ + swid, sy_ + rows[k])],
                         (side, 0, 0))
    # Hasp: the clasp's upper part stays on the lid.
    cw2, (y0, y1), (zf, zb) = L.CLASP_W / 2, L.CLASP_Y, L.CLASP_Z
    cut = (y1 - bh) / (y1 - y0)
    rect(lid, "clasp", [(-cw2, bh, zf), (cw2, bh, zf), (cw2, y1, zf), (-cw2, y1, zf)], [1, 0, 0, 1], [cut, cut, 0, 0], (0, 0, -1))
    for sx in (-1, 1):
        rect(lid, "clasp_edge", [(sx * cw2, bh, zf), (sx * cw2, bh, zb), (sx * cw2, y1, zb), (sx * cw2, y1, zf)],
             [0, 1, 1, 0], [cut, cut, 0, 0], (sx, 0, 0))
    for yy, sy in ((bh, -1), (y1, 1)):
        rect(lid, "clasp_edge", [(-cw2, yy, zf), (cw2, yy, zf), (cw2, yy, zb), (-cw2, yy, zb)], [0, 0, 1, 1], [0, 1, 1, 0], (0, sy, 0))


# --- ladders ---------------------------------------------------------------------------

def build_ladder(mat, name, height, lean_deg, rung_ys, back_at_top, rail_row0=0.0):
    """Two rails and rungs. Rails lean lean_deg back toward -Z; the rails' back faces reach
    z = back_at_top at the top end. Rail texture rows count from the top end of the long rail."""
    b = MeshBuilder(name)
    tan, cos = math.tan(math.radians(lean_deg)), math.cos(math.radians(lean_deg))
    sin = math.sin(math.radians(lean_deg))
    th = L.RAIL / cos

    def zb(y):
        return back_at_top + (height - y) * tan

    def row(y):
        return rail_row0 + (height - y) / cos * L.PPM

    hw = L.LADDER_W / 2
    for side in (-1, 1):
        xo, xi = side * hw, side * (hw - L.RAIL)
        x_lo, x_hi = min(xo, xi), max(xo, xi)
        faces = {
            "rail_front": ([(x_lo, 0, zb(0) + th), (x_hi, 0, zb(0) + th), (x_hi, height, zb(height) + th), (x_lo, height, zb(height) + th)],
                           (0, sin, cos)),
            "rail_back": ([(x_lo, 0, zb(0)), (x_hi, 0, zb(0)), (x_hi, height, zb(height)), (x_lo, height, zb(height))],
                          (0, -sin, -cos)),
            "rail_outer": ([(xo, 0, zb(0)), (xo, 0, zb(0) + th), (xo, height, zb(height) + th), (xo, height, zb(height))],
                           (side, 0, 0)),
            "rail_inner": ([(xi, 0, zb(0)), (xi, 0, zb(0) + th), (xi, height, zb(height) + th), (xi, height, zb(height))],
                           (-side, 0, 0)),
        }
        for reg, (pts, out) in faces.items():
            x, y, w, _ = L.REGIONS[reg]
            uvs = [(x, y + row(0)), (x + w, y + row(0)), (x + w, y + row(height)), (x, y + row(height))]
            b.face(pts, uvs, out)
        rect(b, "rail_top", [(x_lo, height, zb(height)), (x_hi, height, zb(height)),
                             (x_hi, height, zb(height) + th), (x_lo, height, zb(height) + th)],
             [0, 1, 1, 0], [0, 0, 1, 1], (0, 1, 0))

    # Rungs: section turned with the lean, centred on the rail centre line, ends in the rails.
    ax, ay = (cos, -sin)          # along the rail, upward, in (y, z)
    nx, ny = (sin, cos)           # across the rail, toward +Z, in (y, z)
    rx = hw - L.RAIL + L.RUNG_EMBED
    for yr in rung_ys:
        cy, cz = yr, zb(yr) + th / 2
        hh, ht = L.RUNG_H / 2, L.RUNG_T / 2

        def corner(sa, sn):
            return (cy + sa * hh * ax + sn * ht * nx, cz + sa * hh * ay + sn * ht * ny)
        quads = {
            "rung_top": ((corner(1, -1), corner(1, 1)), (ax, ay)),
            "rung_front": ((corner(1, 1), corner(-1, 1)), (nx, ny)),
            "rung_bottom": ((corner(-1, 1), corner(-1, -1)), (-ax, -ay)),
            "rung_back": ((corner(-1, -1), corner(1, -1)), (-nx, -ny)),
        }
        for reg, (((y0, z0), (y1, z1)), (oy, oz)) in quads.items():
            rect(b, reg, [(-rx, y0, z0), (rx, y0, z0), (rx, y1, z1), (-rx, y1, z1)],
                 [0, 1, 1, 0], [0, 0, 1, 1], (0, oy, oz))
    return b.build(mat)


# --- batch 2: the wall face is z = 0, the room -Z ---------------------------------------

def ngon(cx, cy, cz, r, sides, start_deg, plane="xz"):
    pts = []
    for k in range(sides):
        a = math.radians(start_deg + k * 360.0 / sides)
        if plane == "xz":
            pts.append((cx + r * math.cos(a), cy, cz + r * math.sin(a)))
        else:
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a), cz))
    return pts


def radial(axis_point, axis):
    """Outward hint for quads around an axis through axis_point."""
    p0, d = Vector(axis_point), Vector(axis).normalized()

    def f(q):
        v = centre_of(q) - p0
        return tuple(v - d * v.dot(d))
    return f


def inward(axis_point, axis):
    out = radial(axis_point, axis)
    return lambda q: tuple(-Vector(out(q)))


def build_torch_bracket(mat):
    b = MeshBuilder("TorchBracket")
    pw, ph, pt = L.BRACKET_PLATE[0] / 2, L.BRACKET_PLATE[1] / 2, L.BRACKET_PLATE[2]
    box(b, (-pw, -ph, -pt), (pw, ph, 0), "sw_iron", skip=("+z",),
        names={"-z": "bracket_plate"}, origins={"-z": (-pw, ph, -pt)})
    ro, ri = L.BRACKET_RING_R
    rz, rh = L.BRACKET_RING_Z, L.BRACKET_RING_H / 2
    ha = L.BRACKET_ARM / 2
    arm_end = rz + (ro + ri) / 2 * math.cos(math.radians(30))  # between the ring's two back flats
    box(b, (-ha, -ha, arm_end), (ha, ha, -pt), "sw_iron", skip=("+z", "-z"))
    lo_o, hi_o = ngon(0, -rh, rz, ro, 6, 0), ngon(0, rh, rz, ro, 6, 0)
    lo_i, hi_i = ngon(0, -rh, rz, ri, 6, 0), ngon(0, rh, rz, ri, 6, 0)
    axis = ((0, 0, rz), (0, 1, 0))
    loop_quads(b, lo_o, hi_o, "sw_iron", radial(*axis))
    loop_quads(b, lo_i, hi_i, "sw_iron_dark", inward(*axis))
    loop_quads(b, hi_o, hi_i, "sw_iron", lambda q: (0, 1, 0))
    loop_quads(b, lo_o, lo_i, "sw_iron", lambda q: (0, -1, 0))
    # The torch itself: a wooden shaft through the ring with a pitch-wrapped head on top. The
    # flame sprite stands on the head. The shaft top hides inside the head, the head bottom
    # is seen from below.
    hs, (s0, s1) = L.BRACKET_SHAFT / 2, L.BRACKET_SHAFT_Y
    box(b, (-hs, s0, rz - hs), (hs, s1, rz + hs), "sw_wood", skip=("+y",))
    hh, (h0, h1) = L.BRACKET_HEAD / 2, L.BRACKET_HEAD_Y
    box(b, (-hh, h0, rz - hh), (hh, h1, rz + hh), "sw_coals")
    return b.build(mat)


def build_brazier(mat):
    b = MeshBuilder("Brazier")
    rim, base = L.BRAZIER_RIM_R, L.BRAZIER_BASE_R
    y0, y1, wall = L.BRAZIER_BASE_Y, L.BRAZIER_RIM_Y, L.BRAZIER_WALL

    def outer_r(y):
        return base + (y - y0) / (y1 - y0) * (rim - base)
    axis = ((0, 0, 0), (0, 1, 0))
    bottom = ngon(0, y0, 0, base, 8, 0)
    top_o = ngon(0, y1, 0, rim, 8, 0)
    top_i = ngon(0, y1, 0, rim - wall, 8, 0)
    floor_i = ngon(0, L.BRAZIER_COALS_Y, 0, outer_r(L.BRAZIER_COALS_Y) - wall, 8, 0)
    loop_quads(b, bottom, top_o, "sw_iron", radial(*axis))
    loop_quads(b, top_o, top_i, "sw_iron", lambda q: (0, 1, 0))
    loop_quads(b, top_i, floor_i, "sw_iron_dark", inward(*axis))
    swatch(b, bottom, "sw_iron_dark", (0, -1, 0))
    mound = (0, L.BRAZIER_COALS_Y + 0.03, 0)
    for k in range(8):
        swatch(b, [floor_i[k], floor_i[(k + 1) % 8], mound], "sw_coals", (0, 1, 0))
    # Three legs, one at the back (+Z) and two at the front, splayed at the foot. Each sits
    # half into the bowl wall near the rim and stands above it.
    hl = L.BRAZIER_LEG / 2
    foot_r, top_r = L.BRAZIER_LEG_R
    legs = []
    for deg in (90, 210, 330):
        d = Vector((math.cos(math.radians(deg)), 0, math.sin(math.radians(deg))))
        tang = Vector((0, 1, 0)).cross(d)
        foot, top = d * foot_r, d * top_r + Vector((0, L.BRAZIER_TOP, 0))
        oriented_box(b, foot, top, tang, d, hl, "sw_iron", skip_ends=(True, False))
        legs.append(d * (foot_r + (top_r - foot_r) * L.BRAZIER_RING_Y / L.BRAZIER_TOP) + Vector((0, L.BRAZIER_RING_Y, 0)))
    for k in range(3):
        a, c = legs[k], legs[(k + 1) % 3]
        side = (c - a).cross(Vector((0, 1, 0)))
        oriented_box(b, a, c, side, (0, 1, 0), 0.01, "sw_iron")
    return b.build(mat)


def build_pipe_outlet(mat, void):
    b = MeshBuilder("PipeOutlet")
    hw, t = L.OUTLET_W / 2, L.OUTLET_T
    box(b, (-hw, 0, -t), (hw, L.OUTLET_W, 0), "sw_stone", skip=("+z", "-y"),
        names={"-z": "outlet_face"}, origins={"-z": (-hw, L.OUTLET_W, -t)})
    cy = L.OUTLET_PIPE_Y
    sec = 1 / math.cos(math.radians(22.5))
    a_out, a_in = L.OUTLET_PIPE
    a_fl = a_out + 0.02
    fl_z = -t - 0.025
    axis = ((0, cy, 0), (0, 0, 1))

    def ring(apothem, z):
        return ngon(0, cy, z, apothem * sec, 8, 22.5 - 90, plane="xy")
    flange_back, flange_front = ring(a_fl, -t), ring(a_fl, fl_z)
    pipe_back, pipe_front = ring(a_out, fl_z + 0.01), ring(a_out, -L.OUTLET_OUT)
    lip_in, cap = ring(a_in, -L.OUTLET_OUT), ring(a_in, L.OUTLET_CAP_Z)
    loop_quads(b, flange_back, flange_front, "sw_iron", radial(*axis))
    loop_quads(b, flange_front, ring(a_out, fl_z), "sw_iron", lambda q: (0, 0, -1))
    loop_quads(b, pipe_back, pipe_front, "sw_iron", radial(*axis))
    loop_quads(b, pipe_front, lip_in, "sw_iron", lambda q: (0, 0, -1))
    loop_quads(b, lip_in, cap, "sw_iron_dark", inward(*axis))
    b.face(cap, [(0, 0)] * len(cap), (0, 0, -1), mat=1)
    return b.build(mat, void)


def build_sluice_lever(mat):
    """The plate and hub, with the bar and knob as a child whose origin is the hub, so the bar turns alone."""
    b = MeshBuilder("SluiceLever")
    pw, ph, pt = L.LEVER_PLATE[0] / 2, L.LEVER_PLATE[1], L.LEVER_PLATE[2]
    box(b, (-pw, 0, -pt), (pw, ph, 0), "sw_iron", skip=("+z", "-y"),
        names={"-z": "lever_plate"}, origins={"-z": (-pw, ph, -pt)})
    hx, hy, hz = L.LEVER_HUB[0] / 2, L.LEVER_HUB[1] / 2, L.LEVER_HUB[2]
    py = L.LEVER_PIVOT_Y
    box(b, (-hx, py - hy, -pt - hz), (hx, py + hy, -pt), "sw_iron", skip=("+z",))
    tilt = math.radians(L.LEVER_TILT_DEG)
    d = Vector((-math.sin(tilt), math.cos(tilt), 0))
    tip = d * L.LEVER_LEN
    bar = MeshBuilder("Handle")
    oriented_box(bar, (0, 0, 0), tip, (0, 0, 1), d.cross(Vector((0, 0, 1))), L.LEVER_BAR / 2, "sw_iron",
                 skip_ends=(False, True))
    k = L.LEVER_KNOB / 2
    box(bar, (tip.x - k, tip.y - k, tip.z - k), (tip.x + k, tip.y + k, tip.z + k), "sw_brass")
    plate, handle = b.build(mat), bar.build(mat)
    handle.parent = plate
    handle.location = to_blender((0, py, -L.LEVER_OFF))
    return plate


def build_gate_bars(mat):
    """One tile of an iron gate, in the plane z = 0, the same on both faces."""
    b = MeshBuilder("GateBars")
    h = L.GATE_BAR / 2
    y0, y1 = L.GATE_Y
    parts = math.ceil((y1 - y0) / 0.6)  # the iron swatch is 0.625 m long
    step = (y1 - y0) / parts
    for x in L.GATE_BAR_XS:
        for k in range(parts):
            skip = ("-y",) if k == parts - 1 else ("-y", "+y")
            box(b, (x - h, y0 + k * step, -h), (x + h, y0 + (k + 1) * step, h), "sw_iron", skip=skip)
    rh, rd = L.GATE_RAIL[0] / 2, L.GATE_RAIL[1] / 2
    for y in L.GATE_RAIL_YS:
        for x0, x1 in ((-L.GATE_W / 2, 0), (0, L.GATE_W / 2)):
            box(b, (x0, y - rh, -rd), (x1, y + rh, rd), "sw_iron", skip=("-x", "+x"))
    return b.build(mat)


def build_gate_lock(mat):
    b = MeshBuilder("GateLock")
    w, h, d = (v / 2 for v in L.GATE_LOCK)
    box(b, (-w, -h, -d), (w, h, d), "sw_iron")
    pw, ph = (v / 2 for v in L.GATE_LOCK_PLATE)
    kw, kh = (v / 2 for v in L.GATE_KEYHOLE)
    for s, back in ((-1, "+z"), (1, "-z")):
        z0, z1 = sorted((s * d, s * (d + 0.01)))
        box(b, (-pw, -ph, z0), (pw, ph, z1), "sw_brass", skip=(back,))
        z0, z1 = sorted((s * (d + 0.01), s * (d + 0.015)))
        box(b, (-kw, -kh, z0), (kw, kh, z1), "sw_iron_dark", skip=(back,))
    return b.build(mat)


def run(b, lo, hi, name, skip=()):
    """A box longer than its swatch, cut into lengths the swatch covers. The joints inside are not built."""
    w, h = (v / L.PPM for v in L.REGIONS[name][2:])
    fit = (min(w, h), h, min(w, h))  # a level face maps x and z onto the swatch, an upright one x or z and y
    cuts = []
    for a in range(3):
        n = max(1, math.ceil((hi[a] - lo[a]) / fit[a] - 1e-6))
        cuts.append([lo[a] + (hi[a] - lo[a]) * k / n for k in range(n + 1)])
    for i in range(len(cuts[0]) - 1):
        for j in range(len(cuts[1]) - 1):
            for k in range(len(cuts[2]) - 1):
                at, inner = (i, j, k), set(skip)
                for a, axis in enumerate("xyz"):
                    if at[a] > 0:
                        inner.add("-" + axis)
                    elif "-" + axis in skip:
                        inner.add("-" + axis)
                    if at[a] < len(cuts[a]) - 2:
                        inner.add("+" + axis)
                box(b, [cuts[a][at[a]] for a in range(3)], [cuts[a][at[a] + 1] for a in range(3)], name, skip=inner)


def grate_bars(b, y0, y1, skip):
    h, z = L.BGATE_BAR / 2, L.BGATE_IRON_Z
    for x in L.BGATE_GRATE_XS:
        run(b, (x - h, y0, z - h), (x + h, y1, z + h), "sw_iron", skip=skip)


def grate_rail(b, y):
    h, d, z = L.BGATE_RAIL[0] / 2, L.BGATE_RAIL[1] / 2, L.BGATE_IRON_Z
    run(b, (L.BGATE_PIERS[0][1], y - h, z - d), (L.BGATE_PIERS[1][0], y + h, z + d), "sw_iron", skip=("-x", "+x"))


def build_gate_base(mat):
    """The foot of the barred gate's grate, up to a cut wall's stub."""
    b = MeshBuilder("GateBase")
    grate_bars(b, L.BGATE_GRATE_FOOT, L.BGATE_BASE_Y, ("-y",))
    grate_rail(b, L.BGATE_GRATE_RAILS[0])
    return b.build(mat)


def build_gate_frame(mat):
    """The barred gate's fixed iron over its base: the rest of the grate and the hinge brackets."""
    b = MeshBuilder("GateFrame")
    under = L.BGATE_LINTEL_Y
    grate_bars(b, L.BGATE_BASE_Y, under, ("-y", "+y"))
    for y in L.BGATE_GRATE_RAILS[1:]:
        grate_rail(b, y)
    z, h = L.BGATE_IRON_Z, L.LEAF_KNUCKLE[1] / 2
    for pin, (x0, x1) in zip(L.BGATE_HINGES, ((L.BGATE_PIERS[1][1], L.BGATE_HINGES[0]), (L.BGATE_HINGES[1], L.BGATE_PIERS[2][0]))):
        for y in (L.LEAF_RAILS[0], L.LEAF_RAILS[-1]):  # the bracket each knuckle sits on
            box(b, (x0, y - h - 0.04, z - 0.04), (x1, y - h, z + 0.04), "sw_iron_dark")
    return b.build(mat)


def build_gate_leaf(mat, name, lock):
    """One leaf, hung on x = 0 and reaching to +X, the same on both faces. One leaf carries the lock."""
    b = MeshBuilder(name)
    y0, y1 = L.LEAF_Y
    w, s, h, rd = L.LEAF_W, L.LEAF_STILE, L.BGATE_BAR / 2, L.BGATE_RAIL[1] / 2
    left = 0.02
    for x0 in (left, w - s):
        run(b, (x0, y0, -rd), (x0 + s, y1, rd), "sw_iron")
    rh = L.BGATE_RAIL[0] / 2
    for y in L.LEAF_RAILS:
        run(b, (left + s, y - rh, -rd), (w - s, y + rh, rd), "sw_iron", skip=("-x", "+x"))
    gap = (w - 2 * s - left) / (L.LEAF_BARS + 1)
    for k in range(L.LEAF_BARS):
        x = left + s + gap * (k + 1)
        for a, c in zip(L.LEAF_RAILS, L.LEAF_RAILS[1:]):
            run(b, (x - h, a + rh, -h), (x + h, c - rh, h), "sw_iron", skip=("-y", "+y"))
    sl, sh, sd = L.LEAF_STRAP
    kw, kh = (v / 2 for v in L.LEAF_KNUCKLE)
    for y in (L.LEAF_RAILS[0], L.LEAF_RAILS[-1]):
        run(b, (0.0, y - sh / 2, -sd / 2), (sl, y + sh / 2, sd / 2), "sw_iron_dark")
        box(b, (-kw, y - kh, -kw), (kw, y + kh, kw), "sw_iron_dark")
    if lock:
        lw, lh, ld = L.LEAF_LOCK
        cx, cy = w - lw / 2, L.LEAF_RAILS[1]
        box(b, (w - lw, cy - lh / 2, -ld / 2), (w + 0.02, cy + lh / 2, ld / 2), "sw_iron")
        pw, ph = (v / 2 for v in L.GATE_LOCK_PLATE)
        hw, hh = (v / 2 for v in L.GATE_KEYHOLE)
        for side, back in ((-1, "+z"), (1, "-z")):
            z0, z1 = sorted((side * ld / 2, side * (ld / 2 + 0.01)))
            box(b, (cx - pw, cy - ph, z0), (cx + pw, cy + ph, z1), "sw_brass", skip=(back,))
            z0, z1 = sorted((side * (ld / 2 + 0.01), side * (ld / 2 + 0.015)))
            box(b, (cx - hw, cy - hh, z0), (cx + hw, cy + hh, z1), "sw_iron_dark", skip=(back,))
    return b.build(mat)


def build_sluice_board(mat):
    """Upright planks with two iron straps across, in the plane z = 0."""
    b = MeshBuilder("SluiceBoard")
    w, d = (v / 2 for v in L.SLUICE_BOARD)
    y0, y1 = L.SLUICE_Y
    step = 2 * w / L.SLUICE_PLANKS
    parts = math.ceil((y1 - y0) / 0.36)  # the wood swatch is 24 texels long
    tall = (y1 - y0) / parts
    for k in range(L.SLUICE_PLANKS):
        inset = 0.012 if k % 2 else 0.0
        for p in range(parts):
            box(b, (-w + k * step, y0 + p * tall, -d + inset), (-w + (k + 1) * step, y0 + (p + 1) * tall, d - inset), "sw_wood")
    sh, sd = (v / 2 for v in L.SLUICE_STRAP)
    for y in L.SLUICE_STRAP_YS:
        for x0, x1 in ((-w, 0), (0, w)):
            box(b, (x0, y - sh, -sd), (x1, y + sh, sd), "sw_iron")
    return b.build(mat)


def build_sluice_frame(mat):
    """Half posts on both tile edges, so neighbours make whole ones, and the beam between them."""
    b = MeshBuilder("SluiceFrame")
    p = L.SLUICE_POST / 2
    y0, y1 = L.SLUICE_POST_Y
    parts = math.ceil((y1 - y0) / 0.6)
    step = (y1 - y0) / parts
    for x0, x1 in ((-0.5, -0.5 + p), (0.5 - p, 0.5)):
        for k in range(parts):
            box(b, (x0, y0 + k * step, -p), (x1, y0 + (k + 1) * step, p), "sw_iron", skip=("-y",))
    for x0, x1 in ((-0.5, 0), (0, 0.5)):
        box(b, (x0, y1 - 2 * p, -p), (x1, y1, p), "sw_iron")
    return b.build(mat)


def build_culvert_mouth(mat):
    """The headwall a channel runs into or out of: piers, a low arch, a coping and bars. Open at the
    back, where scenes/props/culvert_mouth.tscn hangs the dark."""
    b = MeshBuilder("CulvertMouth")
    hw, ho, fz = L.CULVERT_W / 2, L.CULVERT_OPEN_W / 2, -L.CULVERT_OUT
    y0, y1 = L.CULVERT_Y
    spring, crown = L.CULVERT_SPRING, L.CULVERT_CROWN

    def soffit(x):
        return spring + (crown - spring) * math.sqrt(max(0.0, 1 - (x / ho) ** 2))

    for sx in (-1, 1):
        xa, xb = sorted((sx * hw, sx * ho))
        for lo, hi in ((y0, 0.0), (0.0, y1)):
            swatch(b, [(xa, lo, fz), (xb, lo, fz), (xb, hi, fz), (xa, hi, fz)], "sw_stone", (0, 0, -1))
        swatch(b, [(sx * ho, y0, fz), (sx * ho, y0, 0), (sx * ho, spring, 0), (sx * ho, spring, fz)], "sw_stone_dark", (-sx, 0, 0))
        for za, zb in ((fz, fz / 2), (fz / 2, 0)):  # the outer side, over the walkway
            swatch(b, [(sx * hw, 0, za), (sx * hw, 0, zb), (sx * hw, y1, zb), (sx * hw, y1, za)], "sw_stone", (sx, 0, 0))

    ring_h, ring_out = L.CULVERT_RING
    # Even steps round the curve, so the arch stones are near one length.
    xs = [-ho * math.cos(math.pi * k / L.CULVERT_SEGS) for k in range(L.CULVERT_SEGS + 1)]
    for k in range(L.CULVERT_SEGS):
        xa, xb = xs[k], xs[k + 1]
        ya, yb = soffit(xa), soffit(xb)
        swatch(b, [(xa, ya, fz), (xb, yb, fz), (xb, y1, fz), (xa, y1, fz)], "sw_stone", (0, 0, -1))
        swatch(b, [(xa, ya, fz), (xb, yb, fz), (xb, yb, 0), (xa, ya, 0)], "sw_stone_dark", (0, -1, 0))
        # The arch stone: outer edge follows the soffit's own normal.
        out = []
        for x in (xa, xb):
            n = Vector((x * (crown - spring) ** 2, (soffit(x) - spring) * ho ** 2, 0)).normalized()
            out.append((x + n.x * ring_h, soffit(x) + n.y * ring_h))
        zf = fz - ring_out
        front = [(xa, ya, zf), (xb, yb, zf), (*out[1], zf), (*out[0], zf)]
        # One dressed stone of the swatch with its joints, whole on each arch stone.
        x, y, _, _ = L.REGIONS["sw_stone"]
        b.face(front, [(x, y + 15), (x + 19, y + 15), (x + 19, y), (x, y)], (0, 0, -1))
        swatch(b, [(xa, ya, zf), (xb, yb, zf), (xb, yb, fz), (xa, ya, fz)], "sw_stone", (0, -1, 0))
        swatch(b, [(*out[0], zf), (*out[1], zf), (*out[1], fz), (*out[0], fz)], "sw_stone", (0, 1, 0))

    cope_h, over = L.CULVERT_COPING
    parts = 7
    for k in range(parts):
        xa, xb = -hw + 2 * hw * k / parts, -hw + 2 * hw * (k + 1) / parts
        skip = ["+z"] + (["-x"] if k else []) + (["+x"] if k < parts - 1 else [])
        box(b, (xa, y1, fz / 2), (xb, y1 + cope_h, 0), "sw_stone", skip=skip + ["-y", "-z"])
        box(b, (xa, y1, fz - over), (xb, y1 + cope_h, fz / 2), "sw_stone", skip=skip)

    h = L.CULVERT_BAR / 2
    for x in L.CULVERT_BAR_XS:
        top = soffit(x) + 0.03
        parts = math.ceil((top - y0) / 0.6)
        for k in range(parts):
            ya, yb = y0 + (top - y0) * k / parts, y0 + (top - y0) * (k + 1) / parts
            box(b, (x - h, ya, L.CULVERT_BAR_Z - h), (x + h, yb, L.CULVERT_BAR_Z + h), "sw_iron", skip=("-y", "+y"))
    for k in range(6):
        xa, xb = -ho + 2 * ho * k / 6, -ho + 2 * ho * (k + 1) / 6
        box(b, (xa, L.CULVERT_RAIL_Y - h, L.CULVERT_BAR_Z - h * 0.8), (xb, L.CULVERT_RAIL_Y + h, L.CULVERT_BAR_Z + h * 0.8),
            "sw_iron", skip=("-x", "+x"))
    return b.build(mat)


def build_crossing_grate(mat):
    """An open walkway: two iron beams on legs in the water, with the floor drain's square weave between them."""
    b = MeshBuilder("CrossingGrate")
    bw, bh = L.CROSS_BEAM
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 0.5, sx * (0.5 - bw)))
        for z0, z1 in ((-0.5, 0), (0, 0.5)):
            box(b, (x0, -bh, z0), (x1, 0, z1), "sw_grate_iron", skip=("-z", "+z"))
        m, h = (x0 + x1) / 2, L.CROSS_LEG / 2
        for z in L.CROSS_LEG_ZS:
            for y0, y1 in ((L.CROSS_LEG_Y, L.CROSS_LEG_Y / 2 - bh / 2), (L.CROSS_LEG_Y / 2 - bh / 2, -bh)):
                box(b, (m - h, y0, z - h), (m + h, y1, z + h), "sw_grate_iron", skip=("-y", "+y"))
    sw, sh = L.CROSS_SLAT
    ho = 0.5 - bw
    for z in L.CROSS_SLAT_ZS:
        for x0, x1 in ((-ho, 0), (0, ho)):
            box(b, (x0, -sh, z - sw / 2), (x1, 0, z + sw / 2), "sw_grate_iron", skip=("-x", "+x"))
    # The long bars run in pieces between the slats, so no two tops share a plane.
    edges = [-0.5] + [e for z in L.CROSS_SLAT_ZS for e in (z - sw / 2, z + sw / 2)] + [0.5]
    for x in L.CROSS_RIB_XS:
        for z0, z1 in zip(edges[::2], edges[1::2]):
            box(b, (x - sw / 2, -sh, z0), (x + sw / 2, 0, z1), "sw_grate_iron", skip=("-z", "+z"))
    return b.build(mat)


def arch_inner(bottom_y):
    """Opening outline in (x, y): up the left jamb, over the arch, down the right jamb."""
    r, s = L.ARCH_OPEN_W / 2, L.ARCH_SPRING
    pts = [(-r, bottom_y)]
    for k in range(L.ARCH_SEGS + 1):
        a = math.radians(180 - k * 180 / L.ARCH_SEGS)
        pts.append((r * math.cos(a), s + r * math.sin(a)))
    pts.append((r, bottom_y))
    return pts


def build_stair_mouth(mat, void):
    b = MeshBuilder("StairMouth")
    hw, H, s, fz = L.ARCH_W / 2, L.ARCH_H, L.ARCH_SPRING, L.ARCH_FACE_Z
    ro = L.ARCH_OPEN_W / 2
    face_origin = (-hw, H, fz)

    # Facing: two jambs and one piece per arch segment, out to the frame's outer edge.
    for sx in (-1, 1):
        swatch(b, [(sx * hw, 0, fz), (sx * ro, 0, fz), (sx * ro, s, fz), (sx * hw, s, fz)],
               "arch_face", (0, 0, -1), face_origin)
    arc = arch_inner(0)[1:-1]

    def hit(x, y):
        dx, dy = x, y - s
        t = min(hw / abs(dx) if abs(dx) > 1e-6 else 1e9, (H - s) / dy if dy > 1e-6 else 1e9)
        return (dx * t, s + dy * t)
    for k in range(len(arc) - 1):
        (x0, y0), (x1, y1) = arc[k], arc[k + 1]
        o0, o1 = hit(x0, y0), hit(x1, y1)
        poly = [(x0, y0), (x1, y1), o1]
        for cx in (-hw, hw):  # a frame corner between the two rays joins the piece
            corner = (cx, H)
            a0 = math.atan2(o0[1] - s, o0[0])
            a1 = math.atan2(o1[1] - s, o1[0])
            ac = math.atan2(H - s, cx)
            if min(a0, a1) < ac < max(a0, a1):
                poly.append(corner)
        poly.append(o0)
        swatch(b, [(x, y, fz) for x, y in poly], "arch_face", (0, 0, -1), face_origin)
    for sx in (-1, 1):
        swatch(b, [(sx * hw, 0, fz), (sx * hw, 0, 0), (sx * hw, H, 0), (sx * hw, H, fz)], "sw_stone", (sx, 0, 0))
    for k in range(3):  # the top edge in three lengths, each inside the swatch
        xa, xb = -hw + k * 2 * hw / 3, -hw + (k + 1) * 2 * hw / 3
        swatch(b, [(xa, H, fz), (xb, H, fz), (xb, H, 0), (xa, H, 0)], "sw_stone", (0, 1, 0))

    # Reveal: dressed stone through the frame, then the darker passage to the back.
    def reveal(z0, z1, bottom, name):
        outline = arch_inner(bottom)
        near = [(x, y, z0) for x, y in outline]
        far = [(x, y, z1) for x, y in outline]
        for k in range(len(outline) - 1):
            q = [near[k], near[k + 1], far[k + 1], far[k]]
            mx = (outline[k][0] + outline[k + 1][0]) / 2
            my = (outline[k][1] + outline[k + 1][1]) / 2
            hint = (-mx, s - my, 0) if my > s + 1e-6 else (-mx, 0, 0)
            swatch(b, q, name, hint)
    reveal(fz, L.ARCH_FRAME_Z, 0, "sw_stone")
    reveal(L.ARCH_FRAME_Z, L.STAIR_BACK_Z, -L.STAIR_DROP, "sw_stone_dark")
    swatch(b, [(-ro, 0, fz), (ro, 0, fz), (ro, 0, L.ARCH_FRAME_Z), (-ro, 0, L.ARCH_FRAME_Z)], "tread_top", (0, 1, 0))

    # Treads going down into the wall.
    for k in range(L.TREADS):
        z0 = L.ARCH_FRAME_Z + k * L.TREAD_D
        ya, yb = -k * L.TREAD_RISE, -(k + 1) * L.TREAD_RISE
        swatch(b, [(-ro, ya, z0), (ro, ya, z0), (ro, yb, z0), (-ro, yb, z0)], "tread_riser", (0, 0, -1), (-ro, ya, z0))
        swatch(b, [(-ro, yb, z0), (ro, yb, z0), (ro, yb, z0 + L.TREAD_D), (-ro, yb, z0 + L.TREAD_D)],
               "tread_top", (0, 1, 0), (-ro, yb, z0))
    back = [(x, y, L.STAIR_BACK_Z) for x, y in arch_inner(-L.STAIR_DROP)]
    b.face(back, [(0, 0)] * len(back), (0, 0, -1), mat=1)

    # Plinths at the jamb feet, imposts at the springing, the keystone at the crown.
    dz = L.ARCH_DETAIL_Z
    for sx in (-1, 1):
        x0, x1 = sorted((sx * hw, sx * ro))
        box(b, (x0, 0, dz), (x1, 0.22, fz), "sw_stone", skip=("+z", "-y"))
        box(b, (x0, s - 0.04, dz), (x1, s + 0.04, fz), "sw_stone", skip=("+z",))
    box(b, (-0.08, H - 0.22, dz), (0.08, H, fz), "sw_stone", skip=("+z",))
    return b.build(mat, void)


# --- material and export ---------------------------------------------------------------

def atlas_material():
    mat = bpy.data.materials.new("props_atlas")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(str(ATLAS))
    tex.interpolation = "Closest"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.9
    bsdf.inputs["Metallic"].default_value = 0.0
    return mat


def void_material():
    """Black for the dark backs of openings. Godot maps it to props_void.tres (unshaded)."""
    mat = bpy.data.materials.new("props_void")
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.0103, 0.0070, 0.0052, 1.0)  # #1a1410, linear
    bsdf.inputs["Roughness"].default_value = 1.0
    return mat


def export(obj, path):
    bpy.ops.object.select_all(action="DESELECT")
    for part in (obj, *obj.children):
        part.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
                              export_yup=True, export_apply=True, export_materials="EXPORT")


def tri_count(obj):
    return sum(len(p.vertices) - 2 for part in (obj, *obj.children) for p in part.data.polygons)


def main():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    mat = atlas_material()
    chest = build_chest(mat)
    ladder = build_ladder(mat, "Ladder", L.LADDER_H, L.LEAN_DEG, L.RUNG_YS, back_at_top=0.0)
    top = build_ladder(mat, "LadderTop", L.TOP_H, 0.0, L.TOP_RUNG_YS, back_at_top=-L.RAIL / 2)
    shaft = build_ladder(mat, "LadderShaft", L.SHAFT_H, 0.0, L.SHAFT_RUNG_YS, back_at_top=0.04)
    void = void_material()
    models = [(chest, "chest.glb"), (build_chest_open(mat), "chest_open.glb"), (ladder, "ladder.glb"), (top, "ladder_top.glb"), (shaft, "ladder_shaft.glb"),
              (build_torch_bracket(mat), "torch_bracket.glb"), (build_brazier(mat), "brazier.glb"),
              (build_pipe_outlet(mat, void), "pipe_outlet.glb"), (build_sluice_lever(mat), "sluice_lever.glb"),
              (build_stair_mouth(mat, void), "stair_mouth.glb"),
              (build_gate_bars(mat), "gate_bars.glb"), (build_gate_lock(mat), "gate_lock.glb"),
              (build_gate_base(mat), "gate_base.glb"), (build_gate_frame(mat), "gate_frame.glb"),
              (build_gate_leaf(mat, "GateLeaf", False), "gate_leaf.glb"),
              (build_gate_leaf(mat, "GateLeafLock", True), "gate_leaf_lock.glb"),
              (build_sluice_board(mat), "sluice_board.glb"), (build_sluice_frame(mat), "sluice_frame.glb"),
              (build_culvert_mouth(mat), "culvert_mouth.glb"),
              (build_crossing_grate(mat), "crossing_grate.glb")]
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--only" in argv:  # comma-separated file names
        only = argv[argv.index("--only") + 1].split(",")
        models = [m for m in models if m[1] in only]
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for obj, file in models:
        export(obj, OUT_DIR / file)
        cos = [part.location + v.co for part in (obj, *obj.children) for v in part.data.vertices]
        pts = [Vector((c.x, c.z, -c.y)) for c in cos]  # Godot axes
        lo = Vector([min(p[i] for p in pts) for i in range(3)])
        hi = Vector([max(p[i] for p in pts) for i in range(3)])
        print(f"[build] {file}: tris {tri_count(obj)}, min ({lo.x:.3f}, {lo.y:.3f}, {lo.z:.3f}) "
              f"size ({hi.x - lo.x:.3f}, {hi.y - lo.y:.3f}, {hi.z - lo.z:.3f})")
    if "--blend" in argv:
        bpy.ops.wm.save_as_mainfile(filepath=argv[argv.index("--blend") + 1], copy=True)


if __name__ == "__main__":
    main()

"""Software preview renderer for .gltf/.glb files (positions, normals, uv, base colour or texture).
Usage: python -I render_gltf.py OUT_DIR SIZE file1 [file2 ...]
Reads model files as data only. Writes OUT_DIR/<stem>.png (transparent background)."""
import sys, os, json, struct, base64, io
sys.path.insert(0, r'C:\Users\Midge\AppData\Roaming\Python\Python313\site-packages')
import numpy as np
from PIL import Image

CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}


def load(path):
    d = open(path, 'rb').read()
    base = os.path.dirname(path)
    chunks = []
    if d[:4] == b'glTF':
        off = 12
        js = None
        binc = None
        while off < len(d):
            ln, ty = struct.unpack_from('<II', d, off)
            body = d[off + 8:off + 8 + ln]
            if ty == 0x4E4F534A:
                js = json.loads(body)
            elif ty == 0x004E4942:
                binc = body
            off += 8 + ln
        buffers = [binc]
    else:
        js = json.loads(d)
        buffers = []
        for b in js.get('buffers', []):
            u = b.get('uri', '')
            if u.startswith('data:'):
                buffers.append(base64.b64decode(u.split(',', 1)[1]))
            else:
                buffers.append(open(os.path.join(base, u), 'rb').read())
    return js, buffers, base


def accessor(js, buffers, i):
    a = js['accessors'][i]
    bv = js['bufferViews'][a['bufferView']]
    buf = buffers[bv['buffer']]
    nc = NC[a['type']]
    dt = np.dtype(CT[a['componentType']])
    stride = bv.get('byteStride', nc * dt.itemsize)
    start = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    n = a['count']
    if stride == nc * dt.itemsize:
        arr = np.frombuffer(buf, dtype=dt, count=n * nc, offset=start).reshape(n, nc)
    else:
        arr = np.zeros((n, nc), dtype=dt)
        for k in range(n):
            arr[k] = np.frombuffer(buf, dtype=dt, count=nc, offset=start + k * stride)
    if a.get('normalized'):
        arr = arr.astype(np.float32) / np.iinfo(dt).max
    return arr


def get_image(js, buffers, base, idx):
    im = js['images'][idx]
    if 'uri' in im:
        u = im['uri']
        if u.startswith('data:'):
            return Image.open(io.BytesIO(base64.b64decode(u.split(',', 1)[1]))).convert('RGBA')
        p = os.path.join(base, u.replace('%20', ' '))
        return Image.open(p).convert('RGBA')
    bv = js['bufferViews'][im['bufferView']]
    b = buffers[bv['buffer']][bv.get('byteOffset', 0):bv.get('byteOffset', 0) + bv['byteLength']]
    return Image.open(io.BytesIO(b)).convert('RGBA')


def node_matrix(n):
    if 'matrix' in n:
        return np.array(n['matrix'], dtype=np.float64).reshape(4, 4).T
    t = np.array(n.get('translation', [0, 0, 0]), dtype=np.float64)
    q = n.get('rotation', [0, 0, 0, 1])
    s = np.array(n.get('scale', [1, 1, 1]), dtype=np.float64)
    x, y, z, w = q
    R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                  [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                  [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    M = np.eye(4)
    M[:3, :3] = R * s
    M[:3, 3] = t
    return M


def collect(js, buffers, base):
    """returns list of (verts Nx3, normals Nx3, uv Nx2 or None, tris Mx3, material idx)"""
    out = []
    scene = js['scenes'][js.get('scene', 0)]

    def walk(ni, parent):
        n = js['nodes'][ni]
        M = parent @ node_matrix(n)
        if 'mesh' in n:
            for p in js['meshes'][n['mesh']]['primitives']:
                if p.get('mode', 4) != 4:
                    continue
                at = p['attributes']
                P = accessor(js, buffers, at['POSITION']).astype(np.float64)
                P = (np.c_[P, np.ones(len(P))] @ M.T)[:, :3]
                N = accessor(js, buffers, at['NORMAL']).astype(np.float64) if 'NORMAL' in at else None
                if N is not None:
                    N = N @ M[:3, :3].T
                UV = accessor(js, buffers, at['TEXCOORD_0']).astype(np.float64) if 'TEXCOORD_0' in at else None
                if 'indices' in p:
                    I = accessor(js, buffers, p['indices']).reshape(-1, 3).astype(np.int64)
                else:
                    I = np.arange(len(P)).reshape(-1, 3)
                out.append((P, N, UV, I, p.get('material')))
        for c in n.get('children', []):
            walk(c, M)

    for r in scene['nodes']:
        walk(r, np.eye(4))
    return out


def render(path, size=256, yaw=35, pitch=28):
    js, buffers, base = load(path)
    prims = collect(js, buffers, base)
    mats = js.get('materials', [])
    texcache = {}

    def mat_info(mi):
        if mi is None or mi >= len(mats):
            return (np.array([0.7, 0.7, 0.7, 1.0]), None)
        pbr = mats[mi].get('pbrMetallicRoughness', {})
        f = np.array(pbr.get('baseColorFactor', [1, 1, 1, 1]), dtype=np.float64)
        tex = None
        bt = pbr.get('baseColorTexture')
        if bt is not None:
            ti = bt['index']
            if ti not in texcache:
                try:
                    src = js['textures'][ti]['source']
                    texcache[ti] = np.asarray(get_image(js, buffers, base, src), dtype=np.float64) / 255.0
                except Exception:
                    texcache[ti] = None
            tex = texcache[ti]
        return (f, tex)

    return render_prims(prims, mat_info, size, yaw, pitch)


def render_prims(prims, mat_info, size=256, yaw=35, pitch=28):
    allp = np.concatenate([p[0] for p in prims])
    lo, hi = allp.min(0), allp.max(0)
    c = (lo + hi) / 2
    ext = np.linalg.norm(hi - lo) / 2 or 1
    ya, pa = np.radians(yaw), np.radians(pitch)
    Ry = np.array([[np.cos(ya), 0, np.sin(ya)], [0, 1, 0], [-np.sin(ya), 0, np.cos(ya)]])
    Rx = np.array([[1, 0, 0], [0, np.cos(pa), -np.sin(pa)], [0, np.sin(pa), np.cos(pa)]])
    R = Rx @ Ry
    ss = 2  # supersample
    W = size * ss
    scale = W * 0.46 / ext
    color = np.zeros((W, W, 4))
    zbuf = np.full((W, W), -1e18)
    L = np.array([-0.4, 0.8, 0.5])
    L /= np.linalg.norm(L)
    for (P, N, UV, I, mi) in prims:
        base_c, tex = mat_info(mi)
        Pc = (P - c) @ R.T
        sx = Pc[:, 0] * scale + W / 2
        sy = -Pc[:, 1] * scale + W / 2
        sz = Pc[:, 2]
        if N is None:
            N = np.zeros_like(P)
        Nc = N @ R.T
        for tri in I:
            a, b, cc = tri
            x0, y0, x1, y1, x2, y2 = sx[a], sy[a], sx[b], sy[b], sx[cc], sy[cc]
            minx = int(max(np.floor(min(x0, x1, x2)), 0)); maxx = int(min(np.ceil(max(x0, x1, x2)), W - 1))
            miny = int(max(np.floor(min(y0, y1, y2)), 0)); maxy = int(min(np.ceil(max(y0, y1, y2)), W - 1))
            if minx > maxx or miny > maxy:
                continue
            den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
            if abs(den) < 1e-9:
                continue
            xs, ys = np.meshgrid(np.arange(minx, maxx + 1) + 0.5, np.arange(miny, maxy + 1) + 0.5)
            w0 = ((y1 - y2) * (xs - x2) + (x2 - x1) * (ys - y2)) / den
            w1 = ((y2 - y0) * (xs - x2) + (x0 - x2) * (ys - y2)) / den
            w2 = 1 - w0 - w1
            m = (w0 >= 0) & (w1 >= 0) & (w2 >= 0)
            if not m.any():
                continue
            z = w0 * sz[a] + w1 * sz[b] + w2 * sz[cc]
            sub = zbuf[miny:maxy + 1, minx:maxx + 1]
            m &= z > sub
            if not m.any():
                continue
            # face normal for flat shading fallback
            fn = np.cross(Pc[b] - Pc[a], Pc[cc] - Pc[a])
            ln = np.linalg.norm(fn)
            fn = fn / ln if ln > 0 else np.array([0, 0, 1.0])
            if fn[2] < 0:
                pass
            nrm = Nc[a] * 1.0 if N.any() else fn
            if N.any():
                nrm = (w0[..., None] * Nc[a] + w1[..., None] * Nc[b] + w2[..., None] * Nc[cc])
                nl = np.linalg.norm(nrm, axis=-1, keepdims=True)
                nrm = nrm / np.where(nl == 0, 1, nl)
            else:
                nrm = np.broadcast_to(fn, xs.shape + (3,))
            Lc = (L @ R.T)
            diff = np.clip(nrm @ Lc, 0, 1)
            shade = 0.45 + 0.65 * diff
            if tex is not None and UV is not None:
                u = w0 * UV[a, 0] + w1 * UV[b, 0] + w2 * UV[cc, 0]
                v = w0 * UV[a, 1] + w1 * UV[b, 1] + w2 * UV[cc, 1]
                th, tw = tex.shape[:2]
                px = np.clip((u % 1.0) * tw, 0, tw - 1).astype(int)
                py = np.clip((v % 1.0) * th, 0, th - 1).astype(int)
                col = tex[py, px] * base_c
            else:
                col = np.broadcast_to(base_c, xs.shape + (4,)).copy()
            col[..., :3] = np.clip(col[..., :3] * shade[..., None], 0, 1)
            col[..., 3] = 1
            reg = color[miny:maxy + 1, minx:maxx + 1]
            reg[m] = col[m]
            sub[m] = z[m]
    img = Image.fromarray((color * 255).astype(np.uint8), 'RGBA').resize((size, size), Image.LANCZOS)
    return img


if __name__ == '__main__':
    out, size = sys.argv[1], int(sys.argv[2])
    os.makedirs(out, exist_ok=True)
    for f in sys.argv[3:]:
        stem = os.path.splitext(os.path.basename(f))[0]
        try:
            render(f, size).save(os.path.join(out, stem + '.png'))
            print('ok', stem)
        except Exception as e:
            print('FAIL', stem, repr(e))

"""Preview renderer for .obj + .mtl (flat Kd colours). Usage: python -I render_obj.py OUT_DIR SIZE file.obj ..."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, r'C:\Users\Midge\AppData\Roaming\Python\Python313\site-packages')
import numpy as np
import render_gltf as rg


def parse_mtl(path):
    m = {}
    cur = None
    if os.path.exists(path):
        for ln in open(path, encoding='utf8', errors='replace'):
            t = ln.split()
            if not t:
                continue
            if t[0] == 'newmtl':
                cur = t[1]
            elif t[0] == 'Kd' and cur:
                m[cur] = np.array([float(x) for x in t[1:4]])
    return m


def load_obj(path):
    V, N = [], []
    faces = {}
    mtl = {}
    cur = None
    for ln in open(path, encoding='utf8', errors='replace'):
        t = ln.split()
        if not t:
            continue
        if t[0] == 'v':
            V.append([float(x) for x in t[1:4]])
        elif t[0] == 'vn':
            N.append([float(x) for x in t[1:4]])
        elif t[0] == 'mtllib':
            mtl = parse_mtl(os.path.join(os.path.dirname(path), ' '.join(t[1:])))
        elif t[0] == 'usemtl':
            cur = t[1]
        elif t[0] == 'f':
            idx = [tuple((int(x) - 1 if x else None) for x in (w.split('/') + ['', ''])[:3]) for w in t[1:]]
            for k in range(1, len(idx) - 1):
                faces.setdefault(cur, []).append((idx[0], idx[k], idx[k + 1]))
    V = np.array(V); N = np.array(N) if N else None
    prims = []
    cols = {}
    for mname, fl in faces.items():
        P = []; Nn = []; I = []
        for f in fl:
            base = len(P)
            for (vi, ti, ni) in f:
                P.append(V[vi]); Nn.append(N[ni] if (N is not None and ni is not None) else [0, 1, 0])
            I.append([base, base + 1, base + 2])
        cols[mname] = len(prims)
        prims.append((np.array(P), np.array(Nn), None, np.array(I), mname))
    return prims, mtl


def render(path, size=256):
    prims, mtl = load_obj(path)
    def mat_info(mn):
        c = mtl.get(mn, np.array([0.5, 0.5, 0.5]))
        c = np.clip(c, 0, 1) ** (1 / 2.2)
        return (np.array([c[0], c[1], c[2], 1.0]), None)
    return rg.render_prims(prims, mat_info, size)


if __name__ == '__main__':
    out, size = sys.argv[1], int(sys.argv[2])
    os.makedirs(out, exist_ok=True)
    for f in sys.argv[3:]:
        stem = os.path.splitext(os.path.basename(f))[0]
        try:
            render(f, size).save(os.path.join(out, stem + '.png')); print('ok', stem)
        except Exception as e:
            print('FAIL', stem, repr(e))

"""Small see-through holes inside a finished figure take the colour most of their neighbours have."""
import numpy as np
import heads5 as Hd
_h = {vw: np.pad(Hd.picture(Hd.compose(vw, 'cropped', 'plain')), ((0, 1), (0, 1))) for vw in Hd.V}


def plug(u, o, at, vw, most):
    gx, gy = np.where(at[0] == 255, Hd.GW, at[0]), np.where(at[2] == 255, Hd.GH, at[2]); hd = _h[vw][np.minimum(gy, Hd.GH), np.minimum(gx, Hd.GW)]; body = np.where(o > 0, o, u); off = (body == 0) & (hd == 0); seen = ~off; u = u.copy()
    for y, x in np.argwhere(off):
        if seen[y, x]: continue
        st, c, edge, out = [(y, x)], [], [], False; seen[y, x] = True
        while st:
            j, i = st.pop(); c.append((j, i))
            for q, r in ((j + 1, i), (j - 1, i), (j, i + 1), (j, i - 1)):
                if not (0 <= q < off.shape[0] and 0 <= r < off.shape[1]): out = True
                elif not off[q, r]: edge.append(int(body[q, r]))
                elif not seen[q, r]: seen[q, r] = True; st.append((q, r))
        edge = [e for e in edge if e]
        if not out and len(c) <= most and edge:
            for j, i in c: u[j, i] = max(set(edge), key=edge.count)
    return u


def specks(u, o, at, vw):
    """Loose bits under six pixels go. The head counts where even cropped hair has pixels."""
    gx, gy = np.where(at[0] == 255, Hd.GW, at[0]), np.where(at[2] == 255, Hd.GH, at[2])
    m = (u > 0) | (o > 0) | (_h[vw][np.minimum(gy, Hd.GH), np.minimum(gx, Hd.GW)] > 0); seen = ~m; u, o = u.copy(), o.copy()
    for y, x in np.argwhere(m):
        if seen[y, x]: continue
        st, c = [(y, x)], []; seen[y, x] = True
        while st:
            j, i = st.pop(); c.append((j, i))
            for q in range(max(j - 1, 0), min(j + 2, m.shape[0])):
                for r in range(max(i - 1, 0), min(i + 2, m.shape[1])):
                    if not seen[q, r]: seen[q, r] = True; st.append((q, r))
        if len(c) < 6:
            for j, i in c: u[j, i] = o[j, i] = 0
    return u, o


def fill(a, most=3):
    """The same for a joined picture. The game does this last."""
    a = a.copy()
    for y, x in np.argwhere(a == 0):
        if a[y, x]: continue
        st, c, edge = [(y, x)], {(y, x)}, []
        while st and len(c) <= most:
            j, i = st.pop()
            for q, r in ((j + 1, i), (j - 1, i), (j, i + 1), (j, i - 1)):
                if not (0 <= q < a.shape[0] and 0 <= r < a.shape[1]): c |= {(-k, 0) for k in range(1, 9)}
                elif a[q, r]: edge.append(int(a[q, r]))
                elif (q, r) not in c: c.add((q, r)); st.append((q, r))
        if len(c) <= most:
            k = max(sorted(set(edge)), key=edge.count)
            for j, i in c: a[j, i] = k
    return a


def all_(F, most, view):
    o = {}
    for k, t in F.items(): u, v = specks(*t[:3], view(k)); o[k] = (plug(u, v, t[2], view(k), most), v, *t[2:])
    return o

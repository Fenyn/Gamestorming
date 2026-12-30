"""The farm tool and fishing clips of the player's own hero: the poses, tools and timing of tools/art/farm_tools with the outfit's cloth and the place of the head.
python farm5.py OUTFIT: cells/OUTFIT_farm.npz, one entry per picture of assets/sprites/heroes/player_farm. The farm tool scripts are used as they are and not changed."""
import math, os, sys
from places import CELLS, OUTFITS, ROOT, asked
TOOLS = str(ROOT / 'tools/art/farm_tools'); sys.path.insert(0, TOOLS)
import numpy as np
import heads5 as Hd, outfits5
GX, GY, GW, GH = Hd.GX, Hd.GY, Hd.GW, Hd.GH
VIEWS = ('side', 'front', 'back')
ROWS = 124                                      # every farm cell has room for the tallest pictures
CX = dict(front=12.5, side=10.5, back=11.5)     # column over the hips in the outfit's grid
OLD = dict(front=11, side=9, back=11.5)         # the same in Aldric's grid, which also has two rows more
DOWN = 2
CROWN = 3                                       # the row that repeats as the head bends towards us


def outfit(key): return dict(rows={w: [''.join(r) for r in outfits5.top(w, key)] for w in VIEWS}, K=outfits5.OUTFITS[key], slot=outfits5.SLOT)


def setup(CH):
    """Puts the outfit in place of Aldric's coat, arms and head. Runs once in each process."""
    global S, np
    import raster, aldric as PL, wear, body, limbs, swing as S, held
    from raster import v, lerp, shift, IDX, NAMES, W, H, OX, OY, PX, PY, Frame
    from limbs import hull, unit, UA, FA
    K = CH['K']; SL, BR, BARE = K['sl'], K['br'], K.get('bare'); Q = {}

    def reg(i):
        n = f'q{i}_0'; raster.ramp(f'q{i}_', '01%02X00' % i); IDX[n] = len(NAMES) - 1; raster.DOWNIDX = np.append(raster.DOWNIDX, IDX[n]).astype(np.uint8); raster.LUT[IDX[n]] = (1, i, 0, 255); return IDX[n]
    for i in range(1, 46): Q[i] = reg(i)
    assert len(NAMES) < 256
    ART = {}
    for w, R in CH['rows'].items():
        a = np.zeros((62, 34), np.uint8)
        for y, r in enumerate(R):
            for x, k in enumerate(r):
                if k != '.' and y + DOWN < 62: a[y + DOWN, x] = Q[CH['slot'][k]]
        ART[w] = a
    slot = {i: k for k, i in Q.items()}
    DARK = {13: 14, 14: 15, 15: 16, 17: 18, 18: 19, 19: 20, 21: 22, 22: 23, 25: 26, 26: 27, 1: 2, 2: 3}
    TOP = 19

    # ---- arms
    def dress(fn):
        def arm(f, name, sh, u, w, P_, D, back, *a, **k):
            (zf, fore), (zs, slv) = fn(f, name, sh, u, w, P_, D, back, *a, **k); s, e = P_(sh), P_(sh + u * UA); d = e - s; far = bool(back)
            for n, c in fore.layers:
                if n.endswith('bracer'):
                    for i in range(4): c[c == IDX[f'lth{i}']] = Q[BR[i]]
            for n, c in slv.layers:
                old = c.copy(); part = ((PX - s[0]) * d[0] + (PY - s[1]) * d[1]) / max(d @ d, 1)
                for i in range(4):
                    m = old == IDX[f'stl{i}']; c[m] = Q[SL[i]]
                    if BARE and d @ d > 6: c[m & (part > BARE)] = Q[min((2, 2, 3, 3)[i] + far, 4)]
            return (zf, fore), (zs, slv)
        return arm
    S.arm = dress(S.arm); body.arm = dress(body.arm); S.slim = body.slim

    # ---- the skirt hangs over the thighs under it
    def drape(f):
        L = dict(f.layers).get('torso/skirt')
        if L is None or not L.any(): return
        at = [i for i, (n, _) in enumerate(f.layers) if n == 'torso/skirt'][0]; trs = np.zeros((H, W), bool)
        for n, b in f.layers:
            if n.startswith('leg_') or n.startswith('hips'): trs |= np.isin(b, [IDX[f'trs{i}'] for i in range(3)])
        a = f.layers[at][1]; ys = np.flatnonzero(a.any(1)); ground = OY + f.dy + (3 if f.vw == 'side' else 1); R = {}
        for y in np.flatnonzero(trs.any(1)): xs = np.flatnonzero(trs[y]); R[y] = xs[0], xs[-1]
        o = np.zeros_like(a)
        if not R: return
        for i, y in enumerate(ys):
            if y >= ground: continue
            xs = np.flatnonzero(a[y]); l, r = xs[0], xs[-1]; q = R[min(max(y, min(R)), max(R))]; t = min((i + 1) / 4, 1.); lim = 4 + i * .8
            A, Z = int(round(l + (min(max(q[0] - .6, l - lim), l) - l) * t)), int(round(r + (max(min(q[1] + .6, r + lim), r) - r) * t))
            for X in range(max(A, 1), min(Z, W - 2) + 1):
                x = int(round(l + (X - A) / max(Z - A, 1) * (r - l))); c = a[y, x]; o[y, X] = c or (0 if A + 2 < X < Z - 2 and f.vw != 'back' else a[y, xs[np.abs(xs - x).argmin()]])
        f.layers[at] = (f.layers[at][0], o)

    # ---- the chest and skirt from the side
    def side_trunk(f, b, q, P_):
        bd = ART['side']; f.layer('hips/seat'); f.limb([P_(b.hip + b.pf * .6 - b.pu), P_(b.hip + b.u1 * 4)], [5.0, 4.4], 'trs', 1, mid=.1)
        skirt, chest = bd.copy(), bd.copy(); skirt[:body.WAIST] = 0; chest[body.WAIST + 1:] = 0; la, hi = q['lean'], q['lean'] + q.get('bend', 8); base = P_(b.hip + b.u1); cx = 8.5 + CX['side'] - OLD['side']; hem = max(np.flatnonzero(skirt.any(1)))
        f.layer('torso/skirt')
        body.lay(f, 'torso/skirt', body.shear(skirt, la * (.55 if hem < 44 else .3) - q.get('hem', 0) * (4 if hem < 44 else 2), cx, 34), base); f.layers.pop(-2); low = chest.copy(); low[:27] = 0; up = chest.copy(); up[28:] = 0
        S.neat(f); body.lay(f, 'torso/body', body.shear(low, la, cx, 34), base); S.neat(f); m = P_(b.hip + b.u1 * 7.6); body.lay(f, 'torso/chest', body.shear(up, min(hi, 58), cx, 27), m); S.neat(f)
        f.layer('head/neck'); f.a[:] = 0; f.limb([P_(b.top - b.cu * 2), P_(b.neck + b.cu * 1)], [2.6, 2.6], 'skn', 2, mid=-1)
    S.side_trunk = side_trunk

    # ---- the cloth laid round the body, from the front and from behind
    def trunk(f, b, q, P_, vw):
        tex = dict(front=ART['front'], back=ART['back']); near = {}; lag = v(q.get('hem', 0), q.get('hemy', 0), 0); hem = max(np.flatnonzero(tex[vw].any(1))); n = int(110 * (hem - 18) / 20)
        base = b.hip - b.pu * 5 + lag
        for t in np.linspace(0, 1, n):
            row = hem - t * (hem - TOP)
            if row > 38: a = row - 38; c = base - v(0, 0, 1) * a * .95 + lag * .1 * a; F, R = unit(v(b.pf[0], b.pf[1], 0)), b.pr; w, d = 8 + .22 * a, 5.4 + .22 * a
            elif row > 31: a = (row - 31) / 7; c = lerp(b.hip + b.u1 * 2, base, a); F, R = b.pf, b.pr; w, d = 6.3 + 1.7 * a, 4.2 + 1.2 * a
            else:
                a = (31 - row) / 12; c = lerp(b.hip + b.u1 * 2, b.mid, a / .42) if a < .42 else lerp(b.mid, b.top, (a - .42) / .58); m = min(a / .6, 1); F, R = unit(lerp(b.pf, b.cf, m)), unit(lerp(b.pr, b.cr, m)); w, d = 6.2 + (1. * a if a < .8 else .8 - (a - .8) * 9), 4.2 + .6 * math.sin(math.pi * a) - max(0, a - .8) * 8
            y = int(round(row)); spans = {}
            for k, art in tex.items():
                xs = np.flatnonzero(art[y]); spans[k] = (xs[0], xs[-1]) if len(xs) else None
            for g in np.linspace(0, math.tau, 120, endpoint=False):
                sn, cs = math.sin(g), math.cos(g)
                if vw == 'back' and row > 33 and cs > -.1: continue
                if vw == 'front' and row > 38 and cs < .1: continue
                k = 'front' if cs >= 0 else 'back'; sp = spans[k]
                if sp is None: continue
                p = c + R * w * sn + F * d * cs; N = unit(R * sn / w + F * cs / d); mid, half = (sp[0] + sp[1]) / 2, (sp[1] - sp[0]) / 2; x = int(np.clip(round(mid + (-sn if cs >= 0 else sn) * (half + .3)), sp[0], sp[1])); i = tex[k][y, x]
                if not i: continue
                s = P_(p); X, Y = int(math.floor(s[0])), int(math.floor(s[1])); z = f.D(p) * S.PH + p[2] * S.PT; near.setdefault((X, Y), []).append((z, i, N[2], row > 33))
        body_, skirt = np.zeros((H, W), np.uint8), np.zeros((H, W), np.uint8)
        for (X, Y), T in near.items():
            top = max(z for z, *_ in T); T = [t for t in T if t[0] > top - 1.6]; C = [int(t[1]) for t in T]; i = max(set(C), key=lambda c: (C.count(c), -c)); L = sum(t[2] for t in T) / len(T); j = slot[i]
            if j == 14 and L > .72 and X < 3: j = 13
            if j in (13, 14, 17, 18) and L < -.35 and hem < 44 and not (vw == 'back' and T[0][3]): j = DARK[j]
            if j == 13 and hem > 44 and T[0][3]: j = 14
            if 0 <= X + OX < W and 0 <= Y + OY < H: (skirt if sum(t[3] for t in T) * 2 > len(T) else body_)[Y + OY, X + OX] = Q[j]
        for name, a in (('torso/skirt', skirt), ('torso/body', body_)):
            f.layer(name); f.a[:] = a; S.neat(f)
            for _ in range(2):
                z = f.a; nb = [shift(z > 0, *o) for o in ((1, 0), (-1, 0), (0, 1), (0, -1))]
                for y, x in np.argwhere((z == 0) & (sum(m.astype(int) for m in nb) >= 3)): z[y, x] = z[y - 1, x] or z[y + 1, x]
    S.trunk = trunk

    # ---- the head: a bald skull for the painter, and the place of every head pixel for the game
    SKULL = {w: {(x, y): Q[2] for (y, x), c in Hd.HAIR['cropped'][w].items()} for w in VIEWS}

    def head(f, vw, nk, q, hc, P_, b):
        f.at = np.full((3, H, W), 255, np.uint8); grid = {(x - GX, y - GY): (x, y) for y in range(GH) for x in range(GW)}; dx = CX[vw] - OLD[vw]
        def mark(k, cells, at):
            ox, oy = int(round(at[0])) + OX, int(round(at[1])) + OY
            for (x, y), (gx, gy) in cells.items():
                X, Y = x + ox, y + oy
                if 0 <= X < W and 0 <= Y < H:
                    f.at[k, Y, X] = gx
                    if k == 0 or f.at[2, Y, X] == 255: f.at[2, Y, X] = gy
        if vw == 'side':
            px, py = 8.5 + dx, 18.5 - DOWN; t = math.radians(q['nod']); ks, s = -math.tan(t / 2), math.sin(t)
            def turn(cells, tuft):
                o = {}
                for (x, y), c in cells.items():
                    X = x + (int(round(tuft * min(4 - y, 4) / 4)) if y < 4 else 0); u, w = X - px, y - py; u += round(ks * w); w += round(s * u); u += round(ks * w); o[int(u), int(w)] = c
                return o
            tf = q.get('tuft', 0) * .6
            mark(0, turn(grid, tf), nk); mark(1, turn(grid, 0), nk); body.lay(f, 'head/head', turn(SKULL[vw], 0), nk); f.keep |= f.a > 0; return
        k = int(round(max(-1, q['nod'] / 11.5))); c = P_(hc); y0 = c[1] + (8.5 if vw == 'front' else 8.5 - min(max(k, 0), 5) * .5 + max(0, q['lean'] - 20) * .07); tf = q.get('tuft', 0) * .5
        # which row of the head shows in each row: bending to us the crown grows and the face closes up, away from us the crown sinks
        src = list(range(-GY, GH - GY)); i = src.index(CROWN)
        if vw == 'front' and k > 0:
            src = src[:i] + [CROWN] * k + src[i:]
            for r in (14, 9, 13)[:k]: src.remove(r)
            lift = 0
        elif vw == 'back' and k > 0:
            for r in (15, 14, 5, 7, 4)[:min(k, 5) + 1]: src.remove(r)
            lift = min(k, 5) + 1
        else:
            lift = 0
            if vw == 'back': src.remove(15); lift = 1
        cells = {}
        for n, r in enumerate(src):
            for x in range(GW): cells[x - GX, n - GY + lift] = (x, r + GY)
        # columns are laid the way the painted head was: from the middle of the hips' column
        at = v(math.floor(c[0] + .5 - CX[vw]), y0 - 19 + DOWN)
        sway = {(x + (int(round(tf * (4 - y) / 4)) if y < 4 and k <= 1 else 0), y): g for (x, y), g in cells.items()}
        mark(0, sway, at); mark(1, cells, at); rows = {}
        for (x, y), (gx, gy) in cells.items():
            if (gx - GX, gy - GY) in SKULL[vw]: rows[x, y] = Q[2]
        body.lay(f, 'head/head', rows, at); f.keep |= f.a > 0
    S.head = head

    # ---- to slot numbers
    BROWN = dict(brn=46, pal=50, grn=54)
    def number(layer, m):
        fam, i = m[:3], int(m[-1]) if m[-1].isdigit() else 0
        if m[0] == 'q': return int(m[1:].split('_')[0])
        if fam in BROWN: return BROWN[fam] + i
        if fam in ('pur', 'org'): return dict(pur=58, org=60)[fam] + i
        if fam == 'skn': return 63 if layer == 'crop' else 1 + i
        if m.startswith('fx'): return 43 + i
        if fam == 'ink': return 45
        if fam == 'trs': return 36 + i
        if fam == 'lth' and layer.startswith('leg_'): return 32 + i
        if fam == 'lth' and layer == 'head/neck': return min(2 + i, 4)
        return dict(lth=25, stl=39, gld=29)[fam] + i

    def slots(f):
        if f.vw == 'back':      # hair and hood hang over the back, also when he bends away from us
            names = [n for n, _ in f.layers]; h_, t = names.index('head/head'), names.index('torso/body')
            if h_ < t: f.layers.insert(t, f.layers.pop(h_))
        drape(f); f.flat(); fx = np.zeros((H, W), bool)      # drops, seeds and crumbs may lie loose
        for n, a in f.layers: fx = (fx & (a == 0)) | ((a > 0) & n.startswith('fx/'))
        at = [i for i, (n, _) in enumerate(f.layers) if n == 'head/head'][0]; out = []
        for part in (f.layers[:at], f.layers[at + 1:]):
            o = np.zeros((H, W), np.uint8)
            for n, a in part:
                for i in np.unique(a[a > 0]): o[a == i] = number(n, NAMES[i])
            out.append(o)
        return (*out, f.at, fx)
    return slots


def job(what):
    """One clip from one view, in a process of its own as in farm_tools/draw.py."""
    CH, clip, view = what; slots = setup(CH); import clips, swings; made = []; first = S.draw
    def draw(vw, q, prev=None): f = first(vw, q, prev); made.append(slots(f)); return f
    SW = dict(hoe='till', pickaxe='pickaxe', axe='axe', axe_low='axe_low')
    if clip in SW and view == 'front': import front_hits as M; go = lambda: M.job8((clip + '_mid', view))
    elif clip in SW: M = swings; go = lambda: M.pictures6((clip, view))
    elif clip in clips.MORE: import other_tools as M; go = lambda: M.pictures7((clip, view))
    else: import fishing as M; go = lambda: M.job9((clip, view))[0]
    import other_tools as O
    for m in (swings, O): m.draw = draw; m.checked = lambda p, tag: p
    shots = go(); name = SW.get(clip) or {**clips.MORE, **clips.FISH}[clip][0]; o = {}
    # the catch is always seen from the front
    vw = 'front' if clip in ('fish_catch', 'fish_show') else view
    assert len(shots) == len(made)
    for n, (p, (u, ov, at, fx)) in enumerate(zip(shots, made), 1):
        up = p.height - u.shape[0]; pad = lambda a, fill: np.pad(a, ((up, ROWS - p.height), (0, 0)), constant_values=fill); at = np.stack([pad(a, 255) for a in at])
        o[f'{name}_{view}_{n}'] = pad(u, 0), pad(ov, 0), at, vw, p.height, np.where(pad(fx, False), pad(u, 0), 0), np.where(pad(fx, False), pad(ov, 0), 0)
    return o


if __name__ == '__main__':
    from multiprocessing import Pool
    key = asked(OUTFITS, 'jerkin'); CH = outfit(key); import clips
    names = ['hoe', 'pickaxe', 'axe', 'axe_low', *clips.MORE, *clips.FISH]; only = sys.argv[2:] or names
    with Pool(int(os.environ.get('FARM_JOBS', 6)), maxtasksperchild=1) as pool: R = pool.map(job, [(CH, c, w) for c in only for w in VIEWS], chunksize=1)
    F = {k: t for r in R for k, t in r.items()}; view = {k: t[3] for k, t in F.items()}
    import plug5; F = plug5.all_(F, 4, lambda k: view[k])
    F = {k: (np.where(t[2] > 0, t[2], u), np.where(t[3] > 0, t[3], o), at, *t[:2]) for k, (u, o, at, *t) in F.items()}
    CELLS.mkdir(parents=True, exist_ok=True); np.savez_compressed(CELLS / f'{key}_farm.npz', **{f'{k}|{n}': np.asarray(a) for k, t in F.items() for n, a in zip(('under', 'over', 'at', 'view', 'rows'), t)}); print(key, len(F))

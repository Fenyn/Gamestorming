"""What armor looks like on the walking rig: the torso as rows of slots, and the arms and legs dressed part by part."""
import numpy as np
MAIN, SECOND, LEATHER = (13, 14, 15, 16), (17, 18, 19, 20), (25, 26, 27, 28)
METAL = np.array([.13, .42, .62, .8, .95])
def ramp(S, r, n): return np.array([S[f'{r}{j}'] for j in range(n)])
def band(q): return np.array([2, 1, 2, 3, 4, 4])[np.digitize(q, METAL)]
def pick(R, z): return np.array(R)[np.clip(np.round(z).astype(int), 0, len(R) - 1)]


def torso(look, vw, box, mid, hem, S):
    """Rows 17 to hem of a 26 wide grid. Light falls from the left."""
    o = np.zeros((60, 26), int); ST, MAL, TAN, FUR, HID = (ramp(S, r, n) for r, n in (('stm', 6), ('mal', 6), ('tan', 4), ('fur', 4), ('hid', 4))); C, T = np.array(MAIN), np.array(SECOND); away = vw in ('back', 'back34'); front = vw in ('front', 'front34'); side = vw == 'side'; belt = 31
    for y in range(17, hem + 1):
        l, r = box[0 if y == 17 else 1 if y == 18 else 2 if y < 27 else 3 if y < 34 else 4]
        if y > 38 and look not in ('leather', 'breastplate', 'full_plate'): l, r = max(l - 1, 0), r + 1
        x = np.arange(l, r + 1); q = (x - l + .5) / (r - l + 1); d = x - mid; k = y - belt - 2; plain = np.where(q > .78, 2, 1)
        cloth = pick(C, plain); metal = pick(ST, np.array([2, 1, 0, 1, 2, 3, 4])[np.digitize(q, (.12, .26, .4, .52, .68, .88))] if y < 27 else np.array([2, 1, 2, 3, 4])[np.digitize(q, (.12, .42, .66, .88))])
        if look in ('breastplate', 'half_plate', 'full_plate'):
            c = metal
            if y in (24, 28) and away: c = pick(ST, np.searchsorted(ST, metal) + 1)
            if y == 30: c = pick(ST, np.searchsorted(ST, metal) + 1)
            if k >= 0 and look != 'half_plate': c = pick(C, plain + ((x - mid) % 4 == 0) * (y > 35) - ((x - l) == 1) * 1)
            if k >= 0 and look == 'half_plate': z = np.array([1, 2, 3])[np.digitize(q, (.3, .72))]; c = pick(ST, z + (k % 3 == 2) - ((k % 3 == 0) & (q > .05) & (q < .3))) if y < hem - 1 else cloth
        elif look == 'mail':
            z = np.array([1, 2, 3, 4])[np.digitize(q, (.16, .6, .9))]; m = (y % 3 == 1) & ((x + y // 3 * 5) % 9 < 2); c = pick(MAL, np.where(m, np.where(z == 2, 4, z + 1), z))
            if y == hem: c = np.where(x % 4 == 1, 0, MAL[4])
        elif look == 'scale':
            z = np.array([1, 2, 3, 4])[np.digitize(q, (.3 if y < 24 or 33 < y < 38 else .1, .6, .9))]; j, i = y % 4, (x + y // 4 % 2 * 2) % 4; c = pick(ST, np.where((j == 3) & (i < 3), np.where(z > 2, 5, 4), z)) if y < hem else np.full(len(x), LEATHER[3])
        elif look == 'padded':
            z = plain - ((d % 4 == 1) & (q < .4) & (y % 9 < 6)) + (d % 4 == 0); c = pick(C, z)
            if y > hem - 2: c = pick(T, np.where(q > .75, 1, 0))
        elif look == 'hide':
            z = np.where(q > .8, 2, 1) - (q < .1); c = pick(TAN, z + ((d % 5 == 0) & (y > 35)))
            low = 22 + np.array([1, 2, 1, 0])[x % 4]
            f = pick(FUR, np.array([0, 1, 2])[np.digitize(q + (y - 18) * .06, (.35, .85))] + ((x + y * 2) % 5 == 0)); c = np.where(y < low, f, np.where(y == low, FUR[3], c))
            if y > hem - 3: c = pick(FUR, np.where(q > .7, 2, 1) + (y == hem) + ((x % 3 == 0) & (y == hem - 1)))
            if y == hem: c = np.where(x % 3 == 1, 0, c)
        else:
            c = pick(HID, np.where(q > .72, 2, 1) - ((q < .3) & (y < 21)))
            if front or away: c = np.where((d == 0) & (y > 20), HID[3], c)
            if not away and y in (22, 25, 28): c = np.where((np.abs(d) == 3) if front else (x == mid - 1), S['met0'], c)
            if k > 0: c = np.where((d == 0) | (d == -5) | (d == 5), HID[3], c)
        if y in (belt, belt + 1): c = pick(LEATHER, np.where(q > .8, 2, 1) + (y > belt)); 
        if y in (belt, belt + 1) and not away: c = np.where((np.abs(d) <= 1) if front else (x == 13), 29 + (y > belt), c)
        if y == belt + 2 and look not in ('half_plate',): c = np.where(np.isin(c, C[1:2]), C[2], c)
        o[y, l:r + 1] = c
    for y in (17, 18, 19):      # the collar
        l, r = box[0 if y == 17 else 1 if y == 18 else 2]
        if look == 'hide' or y == 19 and not front: continue
        R = LEATHER if look == 'scale' else SECOND; a, b = (mid - 3, mid + 3) if front else (l - 1, r + 1) if y == 17 else (9, 13) if side else (l + 1, r - 1)
        if y == 18 and away: b, a = r - 2, l + 2
        if y == 19: a, b = mid - 1, mid + 1
        for x in range(max(a, 0), b + 1):
            if o[y, x] or y == 17: o[y, x] = R[1 if x > (a + b) / 2 + 1 else 0]
    return o


def dress(look, vw, L, S):
    ST, MAL, FUR, HID = (ramp(S, r, n) for r, n in (('stm', 6), ('mal', 6), ('fur', 4), ('hid', 4))); C, T = np.array(MAIN), np.array(SECOND); D = dict(L); o = []; far = lambda p: int(p.endswith('_l') and vw in ('front34', 'side', 'back34')); H, W = L[0][1].shape; Y, X = np.mgrid[:H, :W]
    def rounds(m):
        """0 on the lit edge to 1 on the dark one, in each row, or in each column when the part lies level."""
        q = np.zeros((H, W)); ys, xs = np.nonzero(m)
        if not len(ys): return q
        for y in np.unique(ys): x = xs[ys == y]; q[y] = (X[y] - x.min()) / max(np.ptp(x), 3)
        if np.ptp(xs) > np.ptp(ys) * 1.3:
            for x in np.unique(xs): y = ys[xs == x]; q[:, x] = (Y[:, x] - y.min()) / max(np.ptp(y), 3)
        return np.clip(q, 0, 1)
    edge = lambda m: m & ~np.roll(m, -1, 0)
    for n, a in L:
        p, _, part = n.partition('/'); a = a.copy(); m = a > 0; k = far(p)
        if p.startswith('arm_'):
            sl = D[p + '/sleeve'] > 0; top = np.nonzero(sl)[0].min() if sl.any() else 0; base = np.clip(a.astype(int) - (101 if part == 'sleeve' else 105 if part == 'bracer' else 1), 0, 3); q = rounds(m); depth = Y - top
            if part == 'hand':
                if look in ('full_plate', 'half_plate'): a[m] = pick(ST, base + (0 if not k else 1))[m]
            elif look in ('full_plate', 'half_plate'):
                z = band(q) + k; z = np.where((part == 'sleeve') & (depth == 5), 4, z); z = np.where((part == 'sleeve') & (depth < 5), np.array([0, 1, 2, 3])[np.digitize(q + depth * .06, (.32, .6, .85))] + k, z); z = z + edge(m) * (part == 'sleeve'); a[m] = pick(ST, z)[m]
            elif look == 'mail':
                z = np.array([1, 2, 3, 4])[np.digitize(q, (.35, .75, .95))] + k; z = np.where((depth < 4) & (q > .1) & (q < .5) & (k == 0), 0, z); r = (Y % 4 == 1) & ((X + Y // 4 * 3) % 5 < 2); a[m] = pick(MAL, np.where(r, z + 1, z))[m]
            elif look == 'padded':
                z = np.array([0, 1, 2])[np.digitize(q, (.2, .8))] + k; z = np.where(k == 0, z, np.maximum(z, 2)); z = np.where(depth % 4 == 3, z + 1, z); a[m] = pick(C, z)[m]
                if part == 'bracer' and m.any(): ys = np.nonzero(m)[0]; c = m & (Y > ys.max() - 2); a[c] = T[k]
            else:
                R = C if part == 'sleeve' else HID if look == 'leather' else np.array(LEATHER); a[m] = pick(R, base)[m]
                if part == 'sleeve':
                    z = np.array([0, 1, 2, 3])[np.digitize(q + depth * .05, (.35, .7, 1.05))] + k
                    if look == 'breastplate': c = m & (depth < 6); a[c] = pick(ST, z)[c]; a[c & (depth == 5)] = ST[3 + k]
                    if look == 'leather': c = m & (depth < 7); a[c] = pick(HID, np.where(depth < 1, 0, 1) + k + (q > .8))[c]; a[c & np.isin(depth, (3, 6))] = HID[3]
                    if look == 'hide': low = 6 + (X % 3 == 1); c = m & (depth <= low); a[c] = pick(FUR, z + ((X + Y * 2) % 5 == 0))[c]; a[c & (depth == low)] = FUR[3]
                    if look == 'scale': c = m & (depth < 9); j, i = depth % 4, (X + depth // 4 % 2 * 2) % 4; w = np.maximum(z, 1); a[c] = pick(ST, np.where((j == 3) & (i < 3), 4 + (w > 2), w))[c]; a[m & (depth == 9)] = C[3]
        elif (p.startswith('leg_') or p == 'hips') and look == 'full_plate':
            z = band(rounds(m)) + k; z = z + edge(m) * (part in ('trousers', 'boot_shin')); ys = np.nonzero(m)[0] if m.any() else np.array([0])
            if part == 'boot_shin': z = np.where((Y < ys.min() + 3), np.array([1, 2, 3])[np.digitize(rounds(m), (.5, .8))] + k, z); z = np.where(Y == ys.min() + 3, 4, z)
            z = np.where(a == 35, 5, z) if part == 'boot_foot' else z; z = np.where(p == 'hips', 4, z); a[m] = pick(ST, z)[m]
        o.append((n, a))
    return o

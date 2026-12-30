"""The six outfits: sizes, sleeves and the chest with its skirt from five sides. Numbers are color slots, see colours5.AT.
hem: last row; skirt, spread: from which row and how fast it spreads over the thighs; sl, br: sleeve and forearm; bare: where a rolled sleeve ends."""
M, S2, LN, LE, SK_ = (13, 14, 15, 16), (17, 18, 19, 20), (21, 22, 23, 24), (25, 26, 27, 28), (1, 2, 3, 4)
BOOT, TROU = (32, 33, 34, 35), (36, 37, 38)
SLOT = dict(a=13, b=14, c=15, C=16, n=17, N=18, m=19, K=20, l=21, k=22, d=25, e=26, f=27, F=28, g=29, G=30, y=30, s=2, S=3)
OUTFITS = dict(
    jerkin=dict(hem=38, sl=LN, br=LN),
    tunic=dict(hem=41, sl=M, br=SK_, bare=.72),
    coat=dict(hem=46, skirt=36, spread=8., sl=M, br=S2),
    apron=dict(hem=dict(front=46, front34=46, side=46, back34=39, back=39), skirt=36, spread=9., sl=M, br=SK_, bare=.8),
    robe=dict(hem=52, skirt=36, spread=12., sl=M, br=M),
    gambeson=dict(hem=43, skirt=37, spread=8., sl=M, br=LE))
# first and last column of the chest, per side: rows 17 18 19-26 27-33 34-
BOX = dict(front=((9, 15), (8, 16), (6, 18), (7, 17), (6, 18)), front34=((9, 15), (8, 16), (6, 18), (7, 17), (6, 18)), side=((8, 13), (7, 14), (6, 14), (7, 14), (6, 14)), back34=((6, 13), (5, 14), (3, 15), (4, 14), (3, 15)), back=((8, 14), (7, 15), (5, 17), (6, 16), (5, 17)))
MID = dict(front=12, front34=14, side=14, back34=9, back=11)


def top(vw, kind):
    """The chest in large flat shapes: a b c C main cloth light to dark, n N m K second cloth, l k linen, d e f F leather, g y brass."""
    hem = OUTFITS[kind]['hem']; hem = hem[vw] if isinstance(hem, dict) else hem; a = [['.'] * 26 for _ in range(60)]; m = MID[vw]; away = vw in ('back', 'back34'); belt = 31; fronts = vw in ('front', 'front34')
    def put(y, x, s):
        for i, k in enumerate(s):
            if k != ' ' and 0 <= x + i < 26 and a[y][x + i] != '.': a[y][x + i] = k
    for y in range(17, hem + 1):
        l, r = BOX[vw][0 if y == 17 else 1 if y == 18 else 2 if y < 27 else 3 if y < 34 else 4]
        if kind in ('coat', 'robe') and y > 38: l -= min((y - 36) // 3, 3); r += min((y - 36) // 3, 3)
        if kind == 'gambeson' and y > 38: l -= 1; r += 1
        l = max(l, 0); w = 3 if vw in ('front34', 'side') and y > 18 else 2
        for x in range(l, r + 1): a[y][x] = 'c' if x > r - w or (x == l and vw in ('front', 'back')) else 'b'
        if not away and y == hem and vw != 'side': a[y][l] = '.'
    row = lambda y: (min(x for x in range(26) if a[y][x] != '.'), max(x for x in range(26) if a[y][x] != '.'))
    def kerchief():
        if fronts: put(17, m - 3, 'NnnnnnN'); put(18, m - 3, 'NnnnnnN'); put(19, m - 3, 'NnnnnN'); put(20, m - 2, 'NnnN'); put(21, m - 1, 'nN'); put(22, m - 1, 'nN'); put(23, m - 1, 'N')
        if vw == 'side': put(17, 7, 'NnnnnnN'); put(18, 10, 'nnnnN'); put(19, 12, 'nnN')
        if away: l, r = BOX[vw][1]; put(17, l - 1, 'N' + 'n' * (r - l) + 'N'); put(18, l, 'N' * (r - l + 1))
    def belted(s='de', buckle=True):
        l, r = BOX[vw][3]
        for y, c in ((belt, s[0]), (belt + 1, s[1])): put(y, l - 1, c * (r - l + 2)); put(y, r - 1, (s[1] + 'ff') if s == 'de' else s[1] * 3)
        if buckle and not away: put(belt, m - 1 if vw != 'side' else 13, 'ggg' if vw != 'side' else 'g'); put(belt + 1, m - 1 if vw != 'side' else 13, 'gfg' if vw != 'side' else 'g')
        a[belt + 2] = ['c' if k == 'b' else k for k in a[belt + 2]]
    if kind == 'jerkin':
        kerchief()
        if fronts:
            for y, w in zip(range(21, 24), (2, 1, 1)): put(y, m + 1, ('l' * w + 'k')[:w + 1])
            for y in range(24, 31): put(y, m, 'c')
        if vw == 'side': [put(y, 13, 'lk') for y in (20, 21)]
        if away: [put(y, m, 'c') for y in range(21, 31)]
        belted()
        for y in range(35, hem + 1):
            if fronts: put(y, m - (y - 34) // 3, 'c' * (1 + (y - 34) // 2))
        if fronts: a[hem][m - 1:m + 2] = '...'
    if kind == 'tunic':
        kerchief()
        if fronts:
            for i, y in enumerate(range(20, 31)): put(y, (8 if vw == 'front' else 9) + int(i * .8), 'ef')
        if away:
            for i, y in enumerate(range(20, 31)): put(y, m + 4 - int(i * .8), 'ef')
        for y in (belt, belt + 1, belt + 2): l, r = BOX[vw][3]; put(y, l - 1, ('n' if y == belt else 'N') * (r - l + 3))
        if vw != 'back': x = dict(front=8, front34=9, side=8, back34=4)[vw]; [put(y, x, s) for y, s in zip(range(34, 40), ('nNN', 'nnN', 'nnN', 'nN', ' nN', ' N'))]
        a[belt + 3] = ['c' if k == 'b' else k for k in a[belt + 3]]
    if kind == 'coat':
        if fronts:
            for y, s in zip(range(17, 24), ('nnnnnn ', 'nnnnnnN', 'NnnnnN', ' NnnnN', '  NnN', '  NN', '')): put(y, m - 3, s)
            for y in range(23, 31): put(y, m, 'c')
            for y in (24, 27, 30): put(y, m - 1, 'g')
        if vw == 'side': put(17, 7, 'NnnnnnN'); put(18, 10, 'nnnnN'); put(19, 12, 'nnN'); [put(y, 13, 'g') for y in (24, 27)]
        if away: l, r = BOX[vw][1]; put(17, l - 1, 'N' + 'n' * (r - l) + 'N'); put(18, l, 'n' * (r - l + 1)); put(19, l + 1, 'n' * (r - l - 1)); put(20, l + 2, 'N' * (r - l - 3))
        belted()
        for y in range(36, hem + 1):
            k = (y - 35) // 3
            if fronts: put(y, m - k // 2, 'c' + 'c' * k); put(y, m - 4 - k // 2, 'a' if y > 38 else 'b')
            if y > 38: put(y, dict(front=8, front34=8, side=9, back34=6, back=8)[vw], 'c')
            if vw == 'back': put(y, 11, 'cc'); put(y, 14, 'a' if y > 38 else 'b')
        if fronts:
            for y in range(41, hem + 1): a[y][m - 1:m + 1 + (y > 43)] = '.' * (2 + (y > 43))
    if kind == 'apron':      # rolled sleeves, a bib on two straps, a lap to the knee, ties at the back
        bib = dict(front=(8, 16), front34=(9, 17), side=(11, 14)).get(vw)
        if fronts: put(17, m - 3, 'bccccb'); put(18, m - 2, 'cSSc'); put(19, m - 1, 'cc')
        if bib:
            l, r = bib
            for y in range(18, 23): put(y, l, 'n'); put(y, r, 'N') if vw != 'side' else None
            for y in range(22, 32): put(y, l, 'n' * (r - l) + 'N')
            put(22, l, 'n' * (r - l + 1)); put(23, l + 1, 'N' * (r - l - 1))
            for y in range(33, hem + 1):
                L = l - 1 - (y > 38); R = min(row(y)[1], r + 1 + (y > 38))
                for x in range(26):
                    if a[y][x] != '.' and x < L - (y > 39) and y > 39: a[y][x] = '.'
                if vw == 'side' and y > 39: a[y] = [k if x >= L - 1 else '.' for x, k in enumerate(a[y])]
                put(y, L, 'n' * (R - L - 1) + 'NN')
                if y > 35: put(y, l + 2, 'N'); put(y, r - 2, 'N') if fronts else None
            put(hem, 0, ''.join('N' if k in 'nN' else k if k != '.' else ' ' for k in a[hem]))
            if fronts: put(36, l + 3, 'NNNN'); put(37, l + 3, 'mnnm'); put(38, l + 3, 'mnnm')
        else:
            x0, x1 = row(24)
            for y in range(19, 31): q = min((y - 19) * .5, 5); put(y, int(x0 + 2 + q), 'n'); put(y, int(x1 - 2 - q), 'N')
        l, r = BOX[vw][3]; put(belt, l - 1, 'n' * (r - l + 1) + 'NN'); put(belt + 1, l - 1, 'N' * (r - l + 3))
        if away: put(belt, m - 1, 'nNn'); put(belt + 1, m - 1, 'mNm'); [put(y, m - 1, s) for y, s in zip(range(33, 38), ('n N', 'n N', 'n N', 'N N', '  N'))]; a[belt + 2] = ['c' if k == 'b' else k for k in a[belt + 2]]
    if kind == 'robe':       # a broad collar and a band down the front in the second cloth, a cord, a plain skirt to the shins
        if fronts:
            for y, s in zip(range(17, 21), ('nnnnnnn', 'nnnnnnN', 'NnnnnnN', ' NNnNN')): put(y, m - 3, s)
            for y in range(21, hem + 1): put(y, m - 1, 'nnN' if y < 34 else 'nnN')
        if vw == 'side': put(17, 7, 'NnnnnnN'); put(18, 8, 'nnnnnN'); put(19, 10, 'NnnnN'); [put(y, 13, 'nN') for y in range(20, 40)]; [put(y, row(y)[1] - 1, 'nN') for y in range(39, hem + 1)]
        if away: l, r = BOX[vw][1]; put(17, l - 1, 'N' + 'n' * (r - l) + 'N'); put(18, l, 'n' * (r - l + 1)); put(19, l, 'n' * (r - l + 1)); put(20, l + 1, 'N' * (r - l - 1)); [put(y, m, 'c') for y in range(22, 31)]
        l, r = BOX[vw][3]; put(belt, l - 1, 'd' * (r - l + 1) + 'ee'); put(belt + 1, l - 1, 'c' * (r - l + 3))
        if vw != 'back': x = dict(front=8, front34=9, side=9, back34=5)[vw]; [put(y, x, s) for y, s in zip(range(32, 40), ('d', 'd', 'd', 'd', 'd', 'd', 'ee', 'ee'))]
        for y in range(36, hem + 1):
            l, r = row(y); put(y, l + 2 + (y > 44), 'c'); put(y, r - 4, 'c') if y > 40 else None; put(y, l + 1, 'a') if y > 40 and vw != 'back' else None
            if vw == 'back': put(y, 11, 'c')
        for y in (hem - 1, hem): l, r = row(y); put(y, l, ('n' if y < hem else 'N') * (r - l - 1) + 'NN')
    if kind == 'gambeson':   # quilted: seams down and across, a high collar, a sash
        for y in range(19, hem + 1):
            l, r = row(y)
            for x in range(l, r + 1):
                if (x - m) % 3 == 0 and a[y][x] == 'b': a[y][x] = 'c'
                elif a[y][x] == 'b' and y % 5 == 0 and y < belt: a[y][x] = 'c'
                elif a[y][x] == 'b' and y % 5 == 1 and (x - m) % 3 == 1 and x < m: a[y][x] = 'a'
        if fronts: put(17, m - 3, 'NnnnnN'); put(18, m - 3, 'NnnnnN'); put(19, m - 2, 'NNNN'); [put(y, m, 'N') for y in range(20, belt)]; [put(y, m - 1, 'n') for y in (21, 24, 27, 30)]
        if vw == 'side': put(17, 7, 'NnnnnnN'); put(18, 8, 'nnnnnN'); [put(y, 13, 'N') for y in range(20, belt)]
        if away: l, r = BOX[vw][1]; put(17, l - 1, 'N' + 'n' * (r - l) + 'N'); put(18, l, 'n' * (r - l + 1)); put(19, l, 'N' * (r - l + 1))
        belted()
        put(hem, 0, ''.join('N' if k != '.' else ' ' for k in a[hem]))
        if fronts:
            for y in range(37, hem + 1): a[y][m - (y > 40)] = '.'; put(y, m + 1, 'c')
    return a

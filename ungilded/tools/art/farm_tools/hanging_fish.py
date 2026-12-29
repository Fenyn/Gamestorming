"""Six hanging fish, one letter per pixel, belly to the light, and where the mouth is."""
import json, math, os
from swings import *
from check_picture import checked
C = dict(w='pal0', s='pal1', m='stl1', d='stl2', D='stl3', k='ink0', r='red0', o='org2', g='grn2', G='grn3', y='gld1', Y='gld0', b='gld2', B='lth1', F='lth2', f='skf2', p='grn0', t='trs0', T='trs1', U='trs2', n='brn0', l='lth0')
FISH6 = dict(
fish_roach='''...md....
..wsmd...
..wrsd...
.wsssmd..
owssmmd..
owssmmdd.
.wwssmmdD
rwsssmmdD
rwwssmdDD
.wsssmd..
r.wssmd..
rrwsmd...
...wmd...
..rwdr...
.rrr.rr..
.rr...rr.''',
fish_perch='''....gG....
...wgG....
..wykG....
..wygGG...
.owGGGG.D.
oowyygGDD.
.owyygGGDD
..wGGGGGDD
rwwyygGGD.
rrwyygGDD.
r.wGGGGD..
..wyygG...
r.wyygGD..
rrwGGGDD..
.r.wygGD..
...wyG....
...wGG....
..rrorr...
.rrr.rrr..
.rr...rr..''',
fish_trout='''...bB...
..YbB...
..YkbB..
.YYbbB..
.YbkbB..
lYbbkB..
lYrbbBB.
.YbbkBB.
.YYbbBBF
.YbrbkBF
.YbbbBFF
.YYkbBF.
lYbbkB..
lYrbbB..
.YYbkB..
..YbbB..
l.YrbB..
llYbbBF.
l.YbkB..
..YbB...
..lbBl..
.llbbBl.
.llllll.''',
fish_carp='''.....bb......
....YbBB.....
...YYbbB.....
..Y.YkbBB....
..YYybbBB....
..YybybbBB...
.fYbybybBBF..
ffYybybybBFF.
ffYbybybyBBFF
.YYybybybbBFF
.YYbybybyBBFF
.YYybybybbBFF
fYYbybybyBBF.
ffYybybybBFF.
ff.YbybybBFF.
...YybybBBF..
.ff.YbybBF...
.fffYybBB....
..f.YbyB.....
....YybB.....
...ffbbBf....
..fffbffff...
.ffff.ffff...
.ff.....ff...''',
fish_pike='''...gG....
...gG....
..wgG....
..wgG....
..wgGG...
..wgkG...
.wwggGG..
.wgggGG..
.wgpgGG..
owggggG..
oowgpgG..
.wwgggGG.
.wgpggpG.
.wwggggG.
.wggpgGG.
.wwgggpG.
.wgpgggG.
owwggpGG.
oowpgggG.
.wwgggpG.
..wgpgG..
..wwggG..
.owggpGo.
oowpggGoo
ooowggGoo
oo.wpgG.o
...wggG..
...wgG...
..oogGoo.
.ooo.ooo.
.oo...oo.''')
def eel(n=30):
    R = []
    for i in range(n):
        x = 6 + 2.6 * math.sin(max(0, i - 3) / n * math.tau * 1.15); wide = 3 if i < 2 else 4 if i < 21 else 3 if i < 27 else 2; r = ['.'] * 13; a = int(round(x)) - 2
        for j in range(wide): r[a + j] = ('n' if i < 22 else 'b') if j == 0 else 'T' if j == wide - 1 else 't'
        if 7 < i: r[a + wide] = 'U'      # the one long fin along the back
        if i > 15: r[a - 1] = 'b'
        if i == 2: r[a + 1] = 'k'
        if i == 5: r[a + 1] = 'T'
        R.append(''.join(r))
    return R
ROWS = {k: s.split('\n') for k, s in FISH6.items()}; ROWS['fish_eel'] = eel()
def picture(k):
    R = ROWS[k]; w = max(map(len, R)); m = Image.new('RGBA', (w + 2, len(R) + 2))
    for y, r in enumerate(R):
        for x, c in enumerate(r):
            if c != '.': m.putpixel((x + 1, y + 1), PAL[C[c]] + (255,))
    top = [x for x, c in enumerate(R[0]) if c != '.']; return checked(m, k), [top[0] + 1 + (len(top) - 1) // 2, 1]

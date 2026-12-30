"""The head parts of the player's own hero on one skull: 8 hairstyles, 4 faces, 4 beards, 4 kinds of headwear, five sides each.
A row is 'first column, letters'. 1-4 hair light to dark, s t u T skin, B brow, W white, I iris, h i j k headwear light to dark (the second cloth colour), '.' nothing.
Every hair grid is the whole head: where it says skin, the face is seen. Headwear: x clears the hair, o keeps what is there; above the row in CUT everything it does not cover is cleared."""
from base_heads import HEAD
V = ('front', 'front34', 'side', 'back34', 'back')
GW, GH, GX, GY = 34, 40, 6, 5      # the head picture, and where column 0 and row 0 of a grid sit in it


def rows(t, y0=0):
    o = {}
    for y, r in enumerate(t.strip().split('\n'), y0):
        r = r.split()
        if len(r) > 1:
            for i, c in enumerate(r[1]):
                if c != '.': o[y, int(r[0]) + i] = c
    return o


def old(k, vw): return {(y, x): dict(B='s', W='s', I='s').get(c, c) for y, r in enumerate(HEAD[k][vw]) for x, c in enumerate(r) if c != '.'}


HAIR = {}
HAIR['tousled'] = {w: old('base', w) for w in V}
HAIR['curls'] = dict(front=old('A', 'front'), front34=old('A', 'front34'), side=rows("""
7 22.222
5 22212222.2
4 2112232122222
3 21122322112233
2 22223221122323
3 32232222232222
2 3222322322223
2 2232232223222.
3 3322322332sss
2 33232433sssss
3 3343234tsssss
2 43343344sssss
3 4434t4ssssss
3 44444t44sst
4 443444444
5 .44tt444
8 tttt"""), back34=rows("""
8 22.2222
6 2222122222.
5 211223212222
4 21122322112222
3 2222322112232233
4 32232222322232
3 322232232222323
3 2232232222322233
4 32232223223223
3 3322322322332334
4 332332332333s
3 43343343433ts
4 4434434443ts
4 44344344t44
5 434434444
7 444tt44
9 ttttt"""), back=rows("""
8 22.222.2
6 22222122222
5 2222232211222
4 222322122322112
4 3222322222321122
4 322322232222322
3 2232222322322223
4 322322232232223
4 332232223223233
3 3322323223232233
4 333233232332334
5 43343343343334
5 4344344344344
6 44344344344
7 444444444
9 tttttt
9 tttttt"""))
HAIR['braid'] = {w: old('B', w) for w in V}
HAIR['cropped'] = dict(front=rows("""
0 .
9 2222222
8 211222222
7 21112222223
7 21122222223
7 22222222223
7 32222222233
7 332ssssss23
7 33ssssssss3
7 3sssssssss3
7 4sssssssss4
6 t4sssssssss4t
6 ttsssssssssst
7 .ssssssssst
9 sssssst
10 sssst
10 ttttt"""), front34=rows("""
0 .
10 2222222
8 2112222222
7 211122222222
7 211222222222
7 222222222222
6 3222222222222
6 3322222ssssss
6 333223sssssss
6 33333tsssssss
7 3433tsssssss
7 443tssssssss
7 .44ttsssssss
8 .4tsssssss
10 tssssss
11 tssss
11 tttt"""), side=rows("""
0 .
8 222222
6 2112222222
5 211122222222
5 2112222222222
4 22222222222222
4 322222222222ss
4 322222223ssss
4 33222223sssss
4 3333323tsssss
4 4333333tssss.s
5 .4443tstsssss
5 .444ttssssss
6 .44tsssssss
7 .ttssssss
8 tttttt
8 tttt"""), back34=rows("""
0 .
8 2222222
6 21122222222
5 211122222222
5 2112222222222
4 22222222222222
4 32222222222223
4 3222222222222s
4 3322222222223s
4 333322222233ts
5 4333333333tss
5 .4443333tt3ts
6 .444444sttss
7 .4444444tss
7 .tttttttt
8 ttttttt
9 ttttt"""), back=rows("""
0 .
8 2222222
7 222222112
6 22222222112
6 22222222112
6 222222222223
5 3222222222223
5 3222222222223
5 3322222222233
5 3333222222333
5 4333333333334
5 t43333333334t
5 t44444444444t
7 444444444
7 .ttttttt
9 ttttt
10 tttt"""))
HAIR['tied'] = dict(front=rows("""
0 .
9 222222
7 2221122222
6 211122222222
6 211222222222
5 22122222232222
5 22222232222223
5 32222ss2222223
5 3222ssss222233
5 332ssssss22333
6 33sssssssss33
6 4ssssssssss34
6 4tsssssssss4
7 4ssssssss.4
7 .4sssssst
10 sssst
10 ttttt"""), front34=rows("""
0 .
9 2222222
7 22112222222
6 211122222222
5 2112222232222
5 22222222222222
4 322222223222222
4 3222222322ss222
4 3322223222ssss23
4 333223333tsssss2
3 343333343tssssss
2 2343..444tssssss
2 2234..tttssssss
2 2223...tsssssss
2 32233...tssssss
3 3223...tssss
3 33223..tttt
3 .32234
4 .3223
4 .3323
5 .33"""), side=rows("""
0 .
8 222222
6 2221122222
5 211122222222
4 2112222222222
4 22222222222222
3 322222222222222
3 322222223222ss
2 .33222232222ss
2 .332233333sss2
1 .3443333.ttssss
0 .RR4444.4tsssss
0 223R.444.tssssss
0 2223...tsssssss
0 32223...tsssss
0 332223...tttt
1 32233..tttt
1 .3223
1 .3322
1 .4333
2 .33
2 .3"""), back34=rows("""
0 .
8 222222
6 22222222222
5 211122222222
4 21122222222222
4 21222222222222
4 222222222222223
4 322222222222223
4 332222222222233
4 333322222223333
5 43333222333343
5 44333RRR3334ts
6 4433RrR344tss
6 .4432223444ts
7 .t222234444
8 t3222234
8 t322223t
8 .322223
8 .332223
8 .332233
9 .32223
9 .33223
9 .3333
10 .33"""), back=rows("""
0 .
9 222222
7 2222222222
6 222222221112
5 22222222222112
5 22222222222222
4 3222222222222223
4 3222222222222223
4 3322222222222233
5 33322222222333
5 43333222233334
5 44333RRRR33344
6 4433RrrR3344
6 .443222233.4
7 .42222234
8 t222233t
8 t322223t
8 .322223
8 .332223
8 .332233
8 .33223
9 .3322
9 .333
10 .3"""))
HAIR['long'] = dict(front=rows("""
0 .
9 2222222
7 22211222222
6 2111222222222
5 211122232222222
5 211222232222222
4 2222223332222223
4 222233ss32222222
4 32233ssssss32223
4 3233sssssss33223
4 3233sssssssss323
4 3223sssssssss322
4 3224sssssssss422
4 3223tsssssss4322
4 32244sssssst4322
3 .222344ssst.43222
3 .22234.tttt.43223
3 .22234......4322
3 .32233......3322
3 .32234......3223
3 .33223......3233
3 .33224.....43223
4 .3324......4333
4 .333........33
4 .43.........4"""), front34=rows("""
0 .
9 22222222
7 22112222222
6 2111222222222
5 21112222322222
5 211222222232222
4 2222222222332222
4 32222222233ss2222
4 3222222233ssss322
3 .322222233ssssss32
3 .3222322333ssssss3
3 .322232234tssssss3
3 .32223223.tssssss
3 .322232234tssssss
3 .3222322344ssss4
2 .322223223444sst43
2 .322232234.tttt.43
2 .322232234.....433
2 .332223234.....43
2 .322233234
2 .332223234
2 .332233244
2 .33223324
3 .3332334
3 .43.334
4 .4..44"""), side=rows("""
0 .
8 222222
6 2221122222
5 211122222222
4 2111222222222
3 22112222222222
3 222222222222223
2 .22222222223222
2 .322222222333ss
2 .32222222233sss
2 .3222232233sssss
1 .3222322233sssss
1 .322223223ttssss.
1 .3222232233tsssss
1 .3222232234tsssss
1 .32222322344ssss
1 .322223223344
1 .3222232234
1 .332223223
1 .322223224
1 .332232234
1 .33223223
1 .33223324
1 .3323334
2 .333.34
2 .43..4"""), back34=rows("""
0 .
8 2222222
6 22222222222
5 211122222222
4 21112222222222
4 211222222222222
3 2222222222222222
3 3222222222222223
3 3222222222222233
3 322222222222223s
3 32222232222322ss
3 322222322223224s
3 322222322223224
3 322222322223233
2 .322222322223233
2 .322222322223223
2 .322222322223223
2 .332222322233223
2 .332222322233233
2 .332223322233233
2 .333223332233234
3 .33223332233234
3 .33233332233234
3 .3333.3332334
4 .433..433.34
5 .4....4"""), back=rows("""
0 .
9 222222
7 2222222222
6 222222221112
5 22222222222112
4 222222222222211
4 2222222222222222
3 32222222222222222
3 32222232222232222
3 32222232222232223
3 32222232222232223
3 32222232222232223
3 32222232222232223
3 32222232222232223
3 32222232222232223
2 .3222232222232223
2 .32222322222322233
2 .33222322222322233
2 .33222332222332233
2 .33222332222332233
2 .33322333222332333
3 .3322333223332333
3 .3332333223332334
3 .433333332.33334
4 .433.3333.3334
5 .4...433..44"""))
HAIR['bob'] = dict(front=rows("""
0 .
9 2222222
7 22222222222
6 2211122222222
5 211112222222222
5 211222222222222
4 2222222222222222
4 32222222222222223
4 32222222222222223
4 32232223222322223
4 3233sssssssss3223
4 3223sssssssss3223
4 3223sssssssss3223
4 3223tsssssss.3223
4 32233ssssss.43223
4 33233.ssst..43233
5 4444.tttt..4444"""), front34=rows("""
0 .
9 22222222
7 22222222222
6 2211122222222
5 21111222222222
4 211122222222222
4 2222222222222222
4 3222222222222222
4 3222222222222222
3 .322222222322322
3 .3222222233sssss2
3 .3222223233ssssss
3 .3222223233ssssss
3 .322222323tssssss
3 .332223233.sssss
4 33223234.tsss
4 444444..tttt"""), side=rows("""
0 .
8 222222
6 2222222222
5 221112222222
4 2111122222222
3 22112222222222
3 222222222222222
3 322222222222222
3 322222222222222
2 .322222222232223
2 .32222222223ssss
2 .32222222323ssss
2 .32222222323sssss
2 .3222222232tssss
2 .3322222233sssss
3 .33222333tttt
4 .444444tttt"""), back34=rows("""
0 .
8 2222222
6 22222222222
5 221112222222
4 21111222222222
4 211122222222222
3 2222222222222222
3 3222222222222222
3 3222222222222222
3 3222222222222223
3 322222222222223s
3 32222222222223ss
3 32222222222223ss
3 3222222222222233
3 3322222222222333
4 33222222222333
4 44444444444444"""), back=rows("""
0 .
9 222222
7 2222222222
6 222222211122
5 22222222111122
4 222222222221122
4 2222222222222222
3 32222222222222222
3 32222222222222222
3 32222222222222223
3 32222222222222223
3 32222222222222223
3 32222222222222223
3 33222222222222233
3 33222222222222233
4 3332222222222333
4 4444444444444444"""))
HAIR['thinning'] = dict(front=rows("""
0 .
9 uusssss
8 uuussssss
7 uuusssssssss
7 uusssssssst
7 ssssssssst
6 2ssssssssst2
5 32ssssssssst23
5 32sssssssss223
5 322sssssssss23
5 332sssssssss33
5 332sssssssss33
5 t33sssssssss3t
6 .4tsssssst4
9 sssssst
10 sssst
10 ttttt"""), front34=rows("""
0 .
10 uussss
8 uuussssss
7 uuusssssssss
7 uussssssssss
6 2usssssssssss
5 322ssssssssssss
5 3222sssssssssss
4 .32222ssssssssss
4 .322223ssssssssss
4 .3322223ssssssss
4 .3332223tsssssss
5 .43t23tssssssss
5 .444.ttsssssss
6 .44.tsssssss
11 tssss
11 tttt"""), side=rows("""
0 .
8 uussss
6 uuussssssss
5 uuussssssssss
4 .uusssssssssss
4 2sssssssssssss
3 322ssssssssssss
3 32222ssssssssss
2 .322222sssssss
2 .3322222ssssss
2 .33322223tsssss.
2 .43332223tssssss
3 .43333t3tssssss
3 .4443.ttssssss
4 .444.tsssssss
7 .ttttttt
8 tttt"""), back34=rows("""
0 .
8 uusssss
6 uuusssssss
5 uuussssssssst
4 .uusssssssssst
4 2ssssssssssssst
3 .222ssssssssss22
3 322222ssssss222
3 3222222222222223
3 332222222222223
3 333222222222233s
4 3332222222233tss
4 433333333333ttss
5 .4433333344tss
6 .444444444t
8 ttttttt
9 ttttt"""), back=rows("""
0 .
9 ssuuss
7 ssssuuusss
6 ssssssuuusst
5 ssssssssuusst
5 2sssssssssssst2
4 222sssssssssst223
4 32222ssssss2222223
4 32222222222222223
4 33222222222222233
4 3332222222222333
5 33333222233333
5 t4333333333334t
6 .44333333344
6 .4444444444
9 tttttt
10 tttt"""))
def patch(name, vw, t): HAIR[name][vw] = {q: c for q, c in HAIR[name][vw].items() if q[0] not in [int(r.split()[0]) for r in t.strip().split('\n')]} | {(int(r.split()[0]), int(r.split()[1]) + i): c for r in t.strip().split('\n') for i, c in enumerate(r.split()[2]) if c != '.'}


patch('curls', 'front', """
12 6 44sssssssst4
13 7 4sssssssst
14 9 sssssst
15 10 sssst
16 10 ttttt""")
patch('curls', 'front34', """
12 7 444tssssssss
13 8 44tsssssss
14 10 tssssss
15 11 tssss
16 11 tttt""")
patch('curls', 'side', """
12 4 4434tssssss
13 5 444ttsssss
14 7 4ttsssss
15 8 ttttt
16 8 tttt""")
patch('curls', 'back34', """
13 5 434434444ts
14 6 444444444t
15 8 tttttt
16 9 ttttt""")
for _w in ('side', 'back34', 'back'):      # the calm clusters of the front inside the scalloped outline
    _o = old('A', _w); HAIR['curls'][_w] = {q: (_o[q] if _o.get(q, 's') in '1234' else '3' if q[0] < 9 else '4') if c in '1234' else c for q, c in HAIR['curls'][_w].items()}
for _w in V:      # curls to the nape: no straight edge between the light and the dark part
    for (_y, _x), _c in list(HAIR['curls'][_w].items()):
        if _c == '4' and 8 < _y < 14 and (_y == 9 or (_x + 2 * _y) % 6 < (4 if _y == 10 else 2)): HAIR['curls'][_w][_y, _x] = '3'
for _y, _x in ((9, 5), (9, 6), (10, 8), (8, 9)): HAIR['curls']['side'][_y, _x] = '2'
for _w in ('side', 'front34'):      # the bob leaves the cheek free
    for (_y, _x), _c in list(HAIR['bob'][_w].items()):
        if 10 <= _y <= 14 and _x >= 12 and _c in '1234' and _x <= dict(side=15, front34=18)[_w]: HAIR['bob'][_w][_y, _x] = 's'
patch('cropped', 'front', """
3 7 21112222223
4 6 2112222222223
5 6 2222222222223
6 6 3222222222233
7 6 332sssssss233
8 6 333sssssss333
9 6 .3sssssssss3.
10 6 t4sssssssss4t
11 6 t4sssssssss4t
12 6 .4sssssssst4""")
patch('cropped', 'back34', """
8 4 33222222222233
9 4 3333222222333s""")
patch('thinning', 'front', """
1 9 uusssss
2 8 uuussssss
3 7 uuussssssss
4 7 uusssssssst
5 7 sssssssssst
6 6 2ssssssssst.2
7 6 32sssssssss23
8 6 32sssssssss23
9 6 33sssssssss33
10 6 33sssssssss33
11 6 t3sssssssss3t
12 7 4sssssssst4
13 8 sssssssst
14 9 sssssst""")
HAIR['thinning']['front'][6, 17] = 's'
patch('thinning', 'back', """
1 9 ssuuss
2 7 ssssuuusss
3 6 ssssssuuusst
4 5 sssssssssuusst
5 5 22ssssssssst22
6 5 2222ssssst2222
7 5 32222222222223
8 5 33222222222233
9 5 33322222222333
10 5 33333222233333
11 5 t433333333334t
12 6 443333333344
13 7 4444444444""")
for _w in ('side', 'front34'):      # the tail hangs closer to the neck
    HAIR['tied'][_w] = {((y, x + 1) if y > 8 and x < 7 and c in '1234R' and not (_w == 'side' and x > 4) else (y, x)): c for (y, x), c in sorted(HAIR['tied'][_w].items(), key=lambda k: -k[0][1])}
LAST = dict(front={13: 16, 14: 15, 15: 14, 16: 14}, front34={13: 17, 14: 16, 15: 15, 16: 14}, side={13: 14, 14: 14, 15: 12, 16: 11}, back34={9: 18, 12: 17, 13: 16, 14: 15, 15: 13, 16: 13}, back={})
EDGE = dict(front=16, front34=18, side=15, back34=18, back=99)
LAST['side'] |= {1: 11, 2: 13, 3: 14, 4: 14, 5: 15}; LAST['front34'] |= {1: 14, 2: 16, 3: 17, 4: 17}
def last(vw, y): return LAST[vw].get(y, EDGE[vw])
def profile(vw, g):
    """The face ends where the face of the first hairstyle ends."""
    if vw in ('front', 'back'): return g
    o = {q: c for q, c in g.items() if c not in 'ustT' or q[1] <= last(vw, q[0])}
    if vw != 'back34':
        for y in range(9, 15):
            xs = [x for (r, x) in o if r == y]
            if xs and o[y, max(xs)] in 'ustT':
                for x in range(max(xs) + 1, last(vw, y) + 1): o[y, x] = 's'
    return o


for _h in ('curls', 'cropped', 'tied', 'long', 'bob', 'thinning'):
    for _w in V: HAIR[_h][_w] = profile(_w, HAIR[_h][_w])
FACES = dict(      # rows 9 to 14, painted on skin only
 plain=dict(front='10 9 BB...BB|11 9 WI...IW', front34='10 12 BB...B|11 12 WI...I', side='10 13 BB|11 13 WI'),
 bright=dict(front='10 9 BB...BB|11 9 WI...IW|12 10 I...I|14 11 ttt', front34='10 12 BB...B|11 12 WI...I|12 13 I...I|14 14 tt', side='10 13 BB|11 13 WI|12 14 I|14 13 tt'),
 stern=dict(front='9 8 B.......B|10 9 BBt.tBB|11 9 tI...It|12 12 t|14 11 TT', front34='9 11 B|10 12 BBt.tB|11 12 tI...I|12 16 t|14 14 TT', side='9 12 B|10 13 BBB|11 13 tI|12 11 t|14 13 TT'),
 freckled=dict(front='10 9 BB...BB|11 9 WI...IW|12 8 t.t.t.t.t|13 9 t.....t', front34='10 12 BB...B|11 12 WI...I|12 11 t.t.t.t|13 12 t...t', side='10 13 BB|11 13 WI|12 11 t.t|13 12 t.t'))
BEARDS = dict(      # painted on skin, cloth and air, never on hair
 short=dict(front='12 7 4.........4|13 7 44.33333.44|14 8 4433T3344|15 9 4333334|16 10 44444', front34='12 10 4|13 10 44.33333|14 9 4443TT334|15 10 4433334|16 11 44444', side='12 9 4|13 9 44.333|14 9 4433T3|15 9 443333|16 10 4444', back34='12 15 4|13 14 443|14 14 443'),
 full=dict(front='11 7 3.........3|12 7 33.......33|13 7 3332222233|14 7 33222T22233|15 7 43222222234|16 8 432222234|17 8 443222344|18 9 4432344|19 10 44344|20 11 444', front34='11 10 3|12 10 33|13 10 33222222|14 10 33222T22|15 10 43222222|16 10 4322222|17 11 432223|18 12 43223|19 13 4434|20 14 44', side='11 9 3|12 9 33|13 9 332222|14 9 333T22|15 9 4332222|16 10 433222|17 10 43322|18 11 4332|19 12 443', back34='11 15 3|12 14 332|13 14 3322|14 14 4333|15 14 443'),
 moustache=dict(front='12 11 3.3|13 9 3332333|14 9 3.....3', front34='12 14 3.3|13 12 332333|14 12 3....3', side='12 14 3|13 12 3332|14 12 3', back34=''),
 goatee=dict(front='13 10 33333|14 10 3.T.3|15 10 33233|16 10 43234|17 11 434', front34='13 13 33333|14 13 3TT.3|15 12 332233|16 12 43233|17 13 4334', side='13 12 3333|14 12 3T.3|15 11 33333|16 11 43333|17 12 4333', back34=''))
HATS = {}
CUT = dict(hat=8, cap=7, hood=99, scarf=8)
HATS['hat'] = dict(front=rows("""
8 hhii.iij
8 hiiiiiijj
7 hhiiiiiiijj
7 hiiiiiiiijj
7 hiiiiiiiijj
7 kkkkkkkkkkk
3 .hhiiiiiiiiiiiiij
2 hhiiiiiiiiiiiiiiijj
3 .jjjjjjjjjjjjjjjjk
6 .kkkkkkkkkkkk""", -2), front34=rows("""
9 hhii.iij
9 hiiiiiijj
8 hhiiiiiiijj
8 hiiiiiiiijj
8 hiiiiiiiijj
8 kkkkkkkkkkk
3 .hhiiiiiiiiiiiiiij
2 hhiiiiiiiiiiiiiiiiijj
3 .jjjjjjjjjjjjjjjjjk
6 .kkkkkkkkkkkkk""", -2), side=rows("""
6 hhii.iij
6 hiiiiiijj
5 hhiiiiiiijj
5 hiiiiiiiijj
5 hiiiiiiiijj
5 kkkkkkkkkkk
1 .hhiiiiiiiiiiiiij
0 hhiiiiiiiiiiiiiiiijj
1 .jjjjjjjjjjjjjjjjjk
4 .kkkkkkkkkkkk""", -2), back34=rows("""
7 hhii.iij
7 hiiiiiijj
6 hhiiiiiiijj
6 hiiiiiiiijj
6 hiiiiiiiijj
6 kkkkkkkkkkk
1 .hhiiiiiiiiiiiiiij
0 hhiiiiiiiiiiiiiiiiijj
0 .hiiiiiiiiiiiiiiijjk
2 .jjjjjjjjjjjjjjjjk""", -2), back=rows("""
8 iiii.iij
7 iiiiiiijj
7 iiiiiiiiijj
6 .iiiiiiiiijj
6 .iiiiiiiiijj
6 .kkkkkkkkkkk
2 .iiiiiiiiiiiiiiij
1 .iiiiiiiiiiiiiiiijj
1 .iiiiiiiiiiiiiiijjk
3 .jjjjjjjjjjjjjjk""", -2))
HATS['cap'] = dict(front=rows("""
9 hiiiiij
7 hhiiiiiiijj
6 hhhiiiiiiiijj
5 hhhiiiiiiiiiijj
5 hhiiiiiiiiiijjj
5 jiiiiiiiiiijjjk
5 kjjjjjjjjjjjkkk
6 .iiiiiiiiiiij
7 .kkkkkkkkkk"""), front34=rows("""
9 hiiiiiij
7 hhiiiiiiiijj
6 hhhiiiiiiiiijj
5 hhhiiiiiiiiiiijj
4 .hhiiiiiiiiiijjj
4 .jiiiiiiiiiiijjjk
5 .kjjjjjjjjjjjkkk
8 ..hiiiiiiiiiij
9 ..kkkkkkkkkkk"""), side=rows("""
8 hiiiiij
6 hhiiiiiiijj
4 hhhiiiiiiiiijj
3 hhhiiiiiiiiiijj
3 hhiiiiiiiiiijjjj
3 jiiiiiiiiiijjjjk
3 kjjjjjjjjjjjkkk
9 ..hiiiiiiiij
11 ..kkkkkkk"""), back34=rows("""
8 hiiiiij
6 hhiiiiiiijj
4 hhhiiiiiiiiijj
3 hhhiiiiiiiiiiijj
3 hhiiiiiiiiiiijjj
3 jiiiiiiiiiiijjjkk
4 kjjjjjjjjjjjkkk
4 .kkkkkkkkkkkkiij"""), back=rows("""
9 iiiiij
7 iiiiiiihjj
5 .iiiiiiiihhjj
4 .iiiiiiiiiihhjj
4 .iiiiiiiiiiihjj
4 .jiiiiiiiiiijjk
4 .kjjjjjjjjjjjkk
5 .kkkkkkkkkkkk"""))
HATS['hood'] = dict(front=rows("""
11 hi
9 hhiiij
7 hhiiiiiijj
6 hhiiiiiiiijj
5 hhiiiiiiiiiijj
4 .hiiijjjjjjiiij
4 hhiijkkkkkkkjiijj
4 hiijkoooooookjiij
4 hiijkoooooookjiij
4 hiijooooooooojiij
4 hiijooooooooojiij
4 hiijooooooooojiij
4 iiijooooooooojijj
4 iiijkoooooookjijj
4 .iiijkooooookjijj
4 .iiiijkkkkkjjijj
3 .iiiiiijjjjjiiijj
3 iiiiiiiiiijiiiiijjj
4 .jjiiiiiijiiiijjj
6 .jjjjjjjjjjjj"""), front34=rows("""
10 hhi
8 hhiiiijj
7 hiiiiiiijj
5 .hiiiiiiiiiijj
5 hhiiiiiiiiiiijj
4 .hiiiiiiijjjjjiij
4 hhiiiiiijkkkkkkjij
4 hiiiiiijkoooooookij
4 hiiiiiijkoooooookj
3 .iiiiiijkoooooooj
3 .iiiiiijkoooooooj
3 .iiiiiijkoooooooj
3 .iiiiiijkooooooojj
3 .iiiiiiijkooooookj
4 .iiiiiijjkooookjj
4 .iiiiiiijjkkkkjij
3 .iiiiiiiijjjjjiijj
3 iiiiiiiiiiiiijiiijj
4 .jjiiiiiiiiiijijjj
6 .jjjjjjjjjjjjj"""), side=rows("""
4 hhi
5 hhiiiiij
4 .hhiiiiiiijj
4 hiiiiiiiiiiijj
3 .hiiiiiiiiiiiijj
3 hiiiiiiiiiiijjij
3 hiiiiiiiiijjkkjij
3 hiiiiiiiijkkoookj
3 iiiiiiiiijkoooo
3 iiiiiiiiijkoooo
3 iiiiiiiiijkoooo
3 iiiiiiiiijkoooo
3 iiiiiiiiijkoooo
3 .iiiiiiiijkooo
3 .iiiiiiiiijkkkj
4 .iiiiiiiijjjjij
4 .iiiiiiiiijiijj
3 .iiiiiiiiiiijijj
4 .jjiiiiiiiijijj
5 .jjjjjjjjjjjj"""), back34=rows("""
10 hhi
8 hhiiiijj
6 hhiiiiiiijj
5 hiiiiiiiiiijj
4 hhiiiiiiiiiiijj
4 hiiiiiiiiiiiiijj
4 hiiiiiiiiiiiiiijk
3 .hiiiiiiiiiiiiiijj
3 .iiiiiiiiiiiiiiijj
3 .iiiiiiiiiiiiiijko
3 .iiiiiiiiiiiiiijko
3 .iiiiiiiiiiiiiijko
3 .iiiiiiiiiiiiiijk
3 .iiiiiiiiiiiiiijj
3 .iiiiijiiiiiiiijj
4 .iiiijiiiiiiijj
3 .iiiiiiijjjjjiiijj
2 .iiiiiiiiiiiiiiijjj
3 .jjiiiiiiiiiiijjj
5 .jjjjjjjjjjjj"""), back=rows("""
10 iih
8 iiiiiihj
7 iiiiiiihhj
5 .iiiiiiiiihhjj
4 .iiiiiiiiiiihjj
4 .iiiiiiiiiiiihjj
3 .iiiiiiiiiiiiihjj
3 .iiiiiiiiiiiiiijj
3 .iiiiiiiiiiiiiijj
3 .iiiiiiijiiiiiijj
3 .iiiiiiijiiiiiijj
3 .iiiiiiijiiiiiijj
3 .iiiiiijjiiiiiijj
3 .iiiiiijiiiiiiijj
4 .iiiiijiiiiiiijj
4 .iiiijjiiiiiijj
3 .iiiiiijjjjiiiijj
2 .iiiiiiiiiiiiiiiijj
3 .jjiiiiiiiiiiiijjj
5 .jjjjjjjjjjjjj"""))
HATS['scarf'] = dict(front=rows("""
0 .
9 hhiiiii
7 hhhiiiiiiij
6 hhhiiiiiiiijj
5 .hhiiiiiiiiiijj
5 .hiiiiiiiiiiijj
5 .iiiiijjjiiiiij
5 .iijjjsssssjjiij
5 .ijkssssssssskjj"""), front34=rows("""
0 .
9 hhiiiiij
7 hhhiiiiiiijj
6 hhhiiiiiiiiijj
5 hhhiiiiiiiiiijj
5 hhiiiiiiiiiiiijj
4 .hiiiiiiiiijjjjij
4 .iiiiiiijjjsssssjj
4 .iiiiijjksssssssj
3 .hiiijj
2 .hiijk
2 hiijk
2 iij
2 ijj
3 j"""), side=rows("""
0 .
8 hhiiiij
6 hhhiiiiiijj
5 hhhiiiiiiiijj
4 hhhiiiiiiiiiij
4 hhiiiiiiiiiiijj
3 .hiiiiiiiiiiijjj
3 .iiiiiiiiijjjssj
3 .iiiiiiijjssss
1 .hiijjjk
0 .hijkk
-1 .hiijk
-1 .iij
-1 .ijj
-1 .jj"""), back34=rows("""
0 .
8 hhiiiij
6 hhhiiiiiijj
5 hhhiiiiiiiijj
4 hhhiiiiiiiiiijj
4 hhiiiiiiiiiiiij
4 hiiiiiiiiiiiiijj
4 iiiiiiiiiiiiiijjk
4 iiiiiiiiiiiiijjk
4 .jiijiiiiiijjk
5 .jhhijjjjkk
4 .hhikkijk
4 .hiij.iij
4 hiij..iij
4 iij....ij
4 jj.....j"""), back=rows("""
0 .
9 iiiihh
7 iiiiiihhhj
6 iiiiiiiihhjj
5 iiiiiiiiiihhjj
5 iiiiiiiiiiihjj
4 .iiiiiiiiiiiiijj
4 .iiiiiiiiiiiiijj
4 .jiiiiiiiiiiijjk
5 .jjiiiiiiijjjk
6 .kjjhhijjjkk
8 .hhikijj
8 .hij.iij
7 .hij..iij
7 .iij...ij
7 .jj....j"""))
# from the side the braid hangs from the nape over the near shoulder and long hair ends behind the jaw, so neither reads as a beard
def side_rows(hair, t):
    g = rows('\n'.join('0 .' if not r.strip() else r.split(None, 1)[1] for r in t.strip().split('\n')), int(t.split()[0])); y0 = min(y for y, _ in g); HAIR[hair]['side'] = {q: c for q, c in HAIR[hair]['side'].items() if q[0] < y0 or q[0] > max(y for y, _ in g)} | g
side_rows('braid', """
14 5 44322tssss
15 5 43223ttt
16 4 43221ttt
17 5 122
18 5 2223
19 6 331
20 6 122
21 5 3222
22 5 133
23 6 122
24 6 2223
25 7 331
26 7 RR
27 6 2223
28 6 3223
29 7 33""")
side_rows('long', """
11 2 322232223tsWIs
12 2 322223223tssss
13 2 322223223tsss
14 2 322223224tsss
15 2 322223224tt
16 2 322223224t
17 2 322223224""")


LETTER = {**{c: i for i, c in enumerate('ustT', 1)}, **{c: i for i, c in enumerate('1234', 5)}, 'B': 9, 'W': 10, 'I': 11, 'R': 18, 'r': 17, **{c: i for i, c in enumerate('hijk', 17)}}


def spots(t):
    for q in (t or '').split('|'):
        if not q: continue
        y, x, s = q.split()
        for i, c in enumerate(s):
            if c != '.': yield (int(y), int(x) + i), c


def compose(vw, hair, face, beard='', hat='', shut=False):
    """One head as slot numbers, GH x GW. The game does the same with the exported pictures."""
    g = dict(HAIR[hair][vw]); SK = set('ustT'); HR = set('1234Rr')
    for q, c in spots(FACES[face].get(vw)):
        if g.get(q) in SK: g[q] = {'W': 't', 'I': 'B'}.get(c, c) if shut else c
    if beard:
        for q, c in spots(BEARDS[beard].get(vw)):
            if g.get(q, '.') not in HR and g.get(q) not in ('B', 'W', 'I'): g[q] = c
    if hat:
        h = HATS[hat][vw]; keep = {q for q, c in h.items() if c == 'o'}
        g = {q: c for q, c in g.items() if (hat != 'hood' and q[0] >= CUT[hat]) or q in keep or (hat != 'hood' and h.get(q) == 's')}
        for q, c in h.items():
            if c in 'os':
                if q[1] <= last(vw, q[0]): g.setdefault(q, 's')
            else: g[q] = c
    return g


def picture(g):
    import numpy as np
    a = np.zeros((GH, GW), np.uint8)
    for (y, x), c in g.items(): a[y + GY, x + GX] = LETTER[c]
    return a

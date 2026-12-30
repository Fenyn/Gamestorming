"""The long shafts, crossbows, blowgun and whip."""
from weapons5 import *


def polearm(L, back_, s):      # a halberd: axe blade, spike at the tip
    d = axe(L, back_, s)
    def g(f, G): d(f, G); head_(f, G, ((L - .5, -1.4), (L + 7, 0), (L - .5, 1.4)), 'stl0')
    return g
def glaive(L, back_):
    def d(f, G):
        f.layer('w'); haft(f, G, -back_, L - 13, 1.1); x = L - 13; head_(f, G, ((x, -1.4), (x + 9, -1.8), (L, -3), (x + 11, 1.6), (x + 5, 3), (x, 1.6))); rim(f, G, (L - .6, -2.6), (x + 10.6, 1.2), (x + 5, 2.6), (x + .6, 1.4)); f.put(poly(P_(G, (x - 1.6, -1.4), (x, -1.4), (x, 1.4), (x - 1.6, 1.4))), 'gld1')
    return d
def lance(L, back_):      # a cone of wood with a small steel tip and a round guard
    def d(f, G):
        f.layer('w'); haft(f, G, -back_, 6, 1.4); f.put(poly(P_(G, (24, -2.4), (L - 5, -.9), (L - 5, .9), (24, 2.4))), 'lth1'); f.tone(poly(P_(G, (24, .4 * up_(G)), (L, .2 * up_(G)), (L, 4 * up_(G)), (24, 4 * up_(G)))), 'lth2'); haft(f, G, 6, 24, 1.2)
        head_(f, G, ((L - 6, -1.6), (L, 0), (L - 6, 1.6)), 'stl0'); f.put(poly(P_(G, (22, -4), (24.4, -4), (24.4, 4), (22, 4))), 'stl1'); f.tone(line(G(22, -4), G(22, 4)), 'stl2')
    return d
def scythe(L, back_):
    def d(f, G):
        f.layer('w'); haft(f, G, -back_, L, 1.1); x = L - 1.5; o = ((x - 2, 0), (x + 2, 0), (x + 1, 8), (x - 4, 15), (x - 12, 20)); i = ((x - 6.4, 13), (x - 2.4, 7)); head_(f, G, (*o, *i)); rim(f, G, o[4], i[0], i[1], (x - 2, 1)); return
    return d
def crossbow(back_, front, nut, s):
    """Held at 0, along the shot. The bow lies flat, so from the side its near half points back and down and its far half is short. draw: how far the string is back, bolt: one lies on the track."""
    def d(f, G, r):
        f.layer('w'); u = up_(G); f.put(poly(P_(G, (-back_, 0), (-back_, 5.2), (-back_ + 4, 4), (-nut - 3, 1.9), (front, 1.5), (front, -1.3), (-nut - 2, -1.3), (-back_ + 4, -.6))), 'lth1')
        f.tone(poly(P_(G, (-back_, 1.6), (-nut - 3, .7), (front, .4), (front, 6), (-back_, 8))), 'lth2'); f.put(line(G(-nut - 2, 2), G(-nut - 4, 5)), 'stl3')
        x = front - 2; n, k = (x - 6 * s, 8.5 * s), (x - 3.6 * s, -5.6 * s)
        for q in (0, 1): f.put(line(G(x + q, 0), G(n[0] + q, n[1])), 'stl0' if q else 'stl1')
        f.put(line(G(x, -1), G(*k)) | line(G(x + 1, -1), G(k[0] + 1, k[1])), 'stl1'); f.put(poly(P_(G, (front - .4, -1.8), (front + 1.8, -1.8), (front + 1.8, 2), (front - .4, 2))), 'stl2')
        t = r['draw']; q = (n[0] + (-nut - n[0]) * t, -1.4) if t else None; g = Frame(); g.layer('s')
        g.put(line(G(*n), G(*q)) | line(G(*k), G(*q)) if t else line(G(*n), G(*k)), 'stl2')
        if r.get('bolt'): g.put(line(G(-nut, -2), G(front + 1, -2)), 'brn0'); g.put(line(G(front + 2, -2), G(front + 4, -2)), 'stl0')
        g.keep |= g.a > 0; f.layers += g.layers; f.keep |= g.keep
    return d
def blowgun(f, G, r): bar(f.layer('w'), G, -20, 12, 1.1, 'lth1', 'lth2')
def whip(f, G):
    f.layer('w'); haft(f, G, -4, 6, 1.1); c = math.cos(math.radians(G.a)); t = G(6, 0); s = 1 if c > -.2 else -1
    pts = [t + v(s * q * (13 if not getattr(G, 'hang', False) else 9), (q * q * 17 if getattr(G, 'hang', False) else 0)) for q in np.linspace(0, 1, 8)] if getattr(G, 'hang', False) else [G(6 + 20 * q, 2.6 * math.sin(q * 6)) for q in np.linspace(0, 1, 8)]
    for a, b in zip(pts, pts[1:]): f.put(line(a, b), 'lth2')
    f.keep |= f.a > 0
# along the shaft from the rear hand, the leading hand is about 17 ahead
POLES = {'staff': ('staff', staff_(37, 17), 36), 'longspear': ('drive', spear(47, 14), 46), 'halberd': ('staff', polearm(39, 15, .95), 42), 'glaive': ('staff', glaive(45, 15), 44), 'scythe': ('staff', scythe(40, 15), 40), 'lance': ('drive', lance(47, 14), 46), 'longhammer': ('staff', hammer(39, 15, .95), 38)}
DRAW.update(POLES)
BIG, SMALL = crossbow(22, 9, 7, 1.), crossbow(4, 13, 1, .8)
DRAW.update({'crossbow': ('aim', BIG, 0), 'crossbow-empty': ('aim', BIG, 0), 'handcrossbow': ('snap', SMALL, 0), 'handcrossbow-empty': ('snap', SMALL, 0)})
DRAW.update( blowgun=('shoot', blowgun, 0), whip=('swing', whip, 25))

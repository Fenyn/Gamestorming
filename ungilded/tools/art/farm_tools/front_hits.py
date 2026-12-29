"""Front hits over the middle of the square. The front pictures are 10 rows taller at the foot."""
import sys, swings; from swings import *
MORE_ROWS = 10; W2 = ('front', 'back')
def mid(f, b): return dict(front=dict(zip((3, 4, 5), f)), back=dict(zip((3, 4, 5), b)))
SLOPE = .25      # the game looks down steeper than the figure is drawn: what reaches ahead lies this much lower (front) or higher (back) per px
class Mid:
    """The tool of a clip, laid out on the ground as the game's camera sees it."""
    def __init__(s, t): s.t = t
    def __getattr__(s, k): return getattr(s.t, k)
    def draw(s, f, q):
        if q['at'] < 3: return s.t.draw(f, q)
        P = f.P; g = SLOPE if f.vw == 'front' else -.04; x0 = q['r'][0]; f.P = lambda a: P(a) + v(0, g * max(0, a[0] - x0))
        s.t.draw(f, q); f.keep |= f.a > 0
_sm = h.smear
def smear8(f, a, b, tool):
    if not isinstance(tool, Mid) or b['at'] != 3: return _sm(f, a, b, tool)
    P = f.P; g = SLOPE if f.vw == 'front' else -.04; hi, lo = tool.frame(a)[1][2], tool.frame(b)[1][2]; x0 = b['r'][0]
    f.P = lambda p: P(p) + v(0, g * max(0, p[0] - x0) * min(1, max(0, (hi - p[2]) / (hi - lo)))); hoe._smear(f, a, b, tool); f.P = P
    if b['stuck'] and f.vw == 'front': f.a[int(math.floor(P(v(b['spot'][0], b['spot'][1], 0))[1] + g * max(0, b['spot'][0] - x0))) + OY:] = 0
h.smear = smear8
def after(f, q, c, fn):
    """Soil and splinters at the place the head is drawn."""
    Q = q; P = f.P; g = (SLOPE if f.vw == 'front' else -.04) * max(0, q['spot'][0] - q['r0']); f.P = lambda a: P(a) + v(0, g); fn(f, q); f.P = P
CL.update({k + '_mid': dict(CL[k], mid=m, after=after, tool=Mid(CL[k]['tool'])) for k, m in dict(
    hoe=mid((((9, 1, 20), -52, -.06, 5.5),) * 2 + (((4, 1.5, 23), -32, -.06, 7),), (((9, 0, 22), -44, -.66),) * 2 + (((4, 1, 25), -24, -.62),)),
    pickaxe=mid((((10, 1, 21), -42, -.06, 5.5),) * 2 + (((4, 1.5, 24), -30, -.06, 7),), (((10, 0, 23), -30, -.66),) * 2 + (((4, 1, 25), -18, -.62),)),
    axe=mid((((11, 1, 24), -26, -.08, 5.5),) * 2 + (((7, 1.5, 27), -14, -.1, 7),), (((11, 0, 26), -8, -.7),) * 2 + (((7, 1, 27), 2, -.66),)),
    axe_low=mid((((9, 1, 21), -50, -.06, 5.5),) * 2 + (((4, 1.5, 23), -36, -.06, 7),), (((9, 0, 22), -38, -.68),) * 2 + (((4, 1, 24), -26, -.62),))).items()})
def job8(a):
    n, w = a; up = MORE_ROWS if w == 'front' else 0; h.LIFT[w] -= up
    try:
        if n.endswith('_mid'): print(n, w, 'short', [round(max(over_reach(q, w).values()), 1) for q in shots6(n, w)])
        P = pictures6((n, w))
    finally: h.LIFT[w] += up
    if not up: return P
    o = []
    for p in P: c = Image.new('RGBA', (p.width, H + up)); c.paste(p, (0, up)); o.append(c)
    return o

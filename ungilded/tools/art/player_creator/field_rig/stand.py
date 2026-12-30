"""The figure standing, with the limbs of the run. The breath lifts chest, arms and head one pixel."""
import hero
from hero import *
FAR = dict(front34='l', back34='l')      # the arm behind the body hangs wider and a little forward, so it reads as an arm and not as a strip


def pose(k=0., vw=''):
    """k 0 stands, 1 the settling picture: knees and arms still a little bent, a little lean."""
    q = {}; hz = TH + SH + FT - .35 - 1.1 * k
    for sd, sg, x in (('l', -1, 1.2 + 2.2 * k), ('r', 1, -1.2 - 2.2 * k)):
        H_ = v(0, sg * HIP, 0); A = v(x - 1., sg * (HIP + .7), -(hz - FT)); d = A - H_; L = np.linalg.norm(d); a = (TH * TH - SH * SH + L * L) / (2 * L); h = math.sqrt(max(TH * TH - a * a, 0)); u = d / L; f = v(1, sg * .25, 0) - u * (v(1, sg * .25, 0) @ u); f = f / np.linalg.norm(f)
        q['leg' + sd] = (H_, H_ + u * a + f * h, A, unit(v(1, sg * .18, 0)), v(0, 0, 1)); s = (1 if sd == 'r' else -1) * k * .25
        far = FAR.get(vw) == sd; q['arm' + sd] = (seg((.12 if far else -.05) + s - .1 * k, sg * (.42 if far else C.get('armout', .13))), seg((.45 if far else .2) + s + .7 * k, sg * (.2 if far else .04)))
    q |= dict(hz=hz, t=.25, turn=0, tuft=0, hem=0, roll=0, tail=-.3, swing=0, low=-hz); return q


def lift(f, vw):
    """The breath: everything over the belt one pixel up. The belt row repeats, so nothing opens."""
    belt = OY - HIPS - 3; o = []
    for n, a in f.layers:
        if n[:4] in ('leg_', 'hips'): o.append((n, a)); continue
        b = np.zeros_like(a)
        if n == 'torso/body': b[:belt] = a[1:belt + 1]; b[belt:] = a[belt:]
        else: b[:-1] = a[1:]
        o.append((n, b))
    f.layers = o; k = np.zeros_like(f.keep); k[:-1] = f.keep[1:]; f.keep |= k; return f


def still(vw, k=0., up=0):
    lean, old = hero.GAIT['run']['lean'], hero.hang; hero.GAIT['run']['lean'] = lean * .5 * k; hero.hang = lambda vw, sd, sg, sh, u, w: (u, w)
    try: f = draw(vw, pose(k, vw))
    finally: hero.GAIT['run']['lean'], hero.hang = lean, old
    return lift(f, vw) if up else f

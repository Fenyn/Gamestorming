"""Pose tables of the ready stance, the walk and the overhead cut."""
import math
from raster import v, rot
import heroes
from heroes import BASE_P, ANKLE
S = math.sin; TAU = math.tau


def heel(toe_x, ang):
    """Ankle for a foot whose toes stay flat, toe tip at toe_x, heel lifted by ang degrees."""
    a = rot(v(*ANKLE), ang); return (toe_x - 4 + a[0], a[1])


def idle(B, n, sec, blinks):
    out = []
    for i in range(n):
        t = i / n * TAU; up = lambda lag: .5 - .5 * math.cos(t - lag); r = lambda x: int(round(x))
        out.append(({**B, 'body': (B['body'][0], B['body'][1] - r(up(0))), 'head': (B['head'][0], B['head'][1] + max(0, r(up(0)) - r(up(.7)))),
                     'hn': (B['hn'][0], B['hn'][1] - r(1.3 * up(.5))), 'hf': (B['hf'][0], B['hf'][1] - r(1.4 * up(1.))),
                     'hem': .9 * S(t - .9), 'tuft': .9 * S(t - 1.3), 'back': .9 * S(t - 1.), 'face': 'blink' if i in blinks else 'on'}, sec))
    return True, None, out


def swing(i, peak):
    """1 when the arm is furthest forward, at frame `peak`; -1 half a cycle later."""
    return math.cos(2 * math.pi * (i - peak) / 12)


def walk_body(i):
    """The shoulders lead, the chest twists with them, the hem trails, and the arms sink 1 px just after each landing."""
    return dict(walk=i, body=(0, 0), lean=0, tw=1.3 * swing(i, 1), hem=-1.2 * swing(i, 3), drop=.8 * math.cos(2 * math.pi * (i - 2.5) / 6))


def walk_p():
    """Sword and shield ride the shoulders, a frame late. The blade tips after the hand."""
    return True, 0, [({**walk_body(i), 'hn': (3 * swing(i, 2), -26.5 - .8 * swing(i, 2)), 'sw': -40 + 6 * swing(i, 3.5), 'nl': (8, 13), 'hf': (18 + 2 * swing(i, 8), -30 - 1 * swing(i, 8)), 'fl': (8, 11)}, .08) for i in range(1, 13)]


LUNGE, LEG = (heel(-9, 24), 24, (24, -5), 0), dict(ll=(10.3, 10.3))
CUT = [{**BASE_P, **p} for p in (
    # gather, lift, coil, hold
    dict(body=(-1, 2), lean=2, hn=(-9, -27), sw=-98, nl=(9, 10), hf=(18, -30), tuft=-1, back=-1, hem=-1, legs=((-13, -5), 0, (12, -5), 0), **LEG),
    dict(body=(-4, 0), lean=-1, hn=(-14, -44), sw=-126, nl=(9, 10.5), hf=(20, -34), tuft=-1, back=-1, hem=-1, legs=((-13.5, -5), 0, (10, -8), 6), **LEG),
    dict(body=(-7, -1), lean=-4, hn=(-15, -58), sw=-160, nl=(10, 12), hf=(16, -40), tuft=1, back=1, hem=2, legs=((-14, -5), 0, (6, -15), 14), **LEG),
    dict(body=(-8, 0), lean=-5, hn=(-17, -57), sw=-167, nl=(10, 12), hf=(16, -39), tuft=1, back=0, hem=1, legs=((-14, -5), 0, (6, -14), 14), **LEG),
    # cut, hit, low
    dict(body=(5, 1), lean=4, tw=3, hn=(25, -42), sw=-32, nl=(10, 11.5), hf=(16, -30), shback=1, tuft=-1, back=-2, hem=-3, face='shout', legs=LUNGE, smear=((3, -37), -158, 27)),
    dict(body=(10, 6), lean=9, tw=4, hn=(29, -20), sw=26, nl=(10, 11.5), hf=(18, -25), shback=1, tuft=-1, back=-2, hem=-3, face='shout', legs=LUNGE, smear=((10, -31), -75, 24)),
    dict(body=(11, 8), lean=10, tw=4, hn=(27, -15), sw=25, nl=(10, 11.5), hf=(18, -23), shback=1, tuft=1, back=1, hem=1, face='shout', legs=LUNGE),
    # push, cover, settle
    dict(body=(5, 3), lean=4, tw=1, hn=(10, -20), sw=30, nl=(9, 12), hf=(21, -35), tuft=1, back=1, hem=2, legs=(heel(-8, 16), 16, (20, -7), 0)),
    dict(body=(-3, -1), lean=-1, hn=(-7, -23), sw=40, nl=(9, 11), hf=(18, -43), tuft=1, back=1, hem=1, legs=((-13.5, -5), 0, (13, -7), -8), **LEG),
    dict(body=(0, 1), lean=0, hn=(0, -26), sw=0, nl=(8.5, 12), hf=(19, -34), tuft=-1, back=0, hem=-1))]


def rest(): return [heroes.player(p) for p, _ in idle(BASE_P, 12, .15, (8,))[2]]
def walk(): return [heroes.player(p) for p, _ in walk_p()[2]]
def attack(): return [heroes.player(p) for p in CUT]

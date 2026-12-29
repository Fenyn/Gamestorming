"""The hoe: few strong poses, a held wind-up, two quick swings, a long held hit, one recovery. The feet stay where they are."""
import sys; import swing as h; from swing import *
MS5 = [130, 40, 40, 110, 140, 80]; NAMES5 = ['Wind-up', 'Swing', 'Swing', 'Hit', 'Settle', 'Recover']
def use():
    h.MS = MS5; h.TOP, h.HIT, h.FREE, h.RAISE = 0, 3, 5, (0, 1); h.T_HIT = sum(MS5[:3]); h.T_FREE = sum(MS5[:5]); h.KEYI = 3
use(); S_ = None
C5 = dict(      # one column per picture. The feet stand at 7 and -9 from first to last.
    hx=[-2.6, -2.6, -3.2, -5, -5.2, -4.6], hz=[22.4, 22.6, 21.6, 19.4, 18.4, 20.6], hy=[1, .6, 0, -1, -1, 0],
    lean=[-6, 0, 12, 27, 29, 16], bend=[-2, 2, 6, 10, 12, 8], twist=[22, 12, 0, -10, -12, -4], nod=[6, 8, 16, 24, 27, 18],
    rx=[4, 12, 15, 8, 7.5, 3], ry=[-1, -1, 0, 1, 1, 2], rz=[41, 42, 33, 23, 22, 22], hoe=[132, 82, 30, S_, S_, -36],
    out=[.34, .3, .25, .22, .22, .25], gap=[10, 9.5, 9, 9, 9, 10])
VIEW5 = dict(side={}, front=dict(hoe=[132, 62, 22, S_, S_, -36], rz=[42, 37, 31, 23, 22, 22], out=[.6, .5, .5, .9, .9, .9], hy=[2, 1, 0, -1.6, -1.8, 0]), back=dict(out=[.62, .55, .6, 1, 1, 1], hy=[2, 1, 0, -1.6, -1.8, 0]))
_smear = h.smear
def smear5(f, a, b, tool):
    _smear(f, a, b, tool)
    if b['stuck']: f.a[int(math.floor(f.P(v(b['spot'][0], b['spot'][1], 0))[1])) + OY:] = 0      # the arc ends at the soil
h.smear = smear5

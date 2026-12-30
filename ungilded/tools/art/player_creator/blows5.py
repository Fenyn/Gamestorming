"""Poses for fists, crossbows and a throw, read by arms5.py. Same marks as there: hn near hand, ho/hf far hand, a weapon angle.
punch and kick are ten pictures on Aldric's timing; kick, throw and reload are clips of their own beside the attack."""
from clips import heel

def frames(*rows): return [dict(r) for r in rows]
G0, G1, C0, C1 = ((-13, -5), 0, (12, -5), 0), ((-13.5, -5), 0, (10, -7), 5), ((-14, -5), 0, (9, -9), 8), ((-14, -5), 0, (6, -15), 14)
PUSH, COVER, LUNGE, FEET = (heel(-8, 16), 16, (20, -7), 0), ((-13.5, -5), 0, (13, -7), -8), (heel(-9, 24), 24, (24, -5), 0), ((-12, -5), 0, (12, -5), 0)
LEG = (10.3, 10.3)
back = dict(tuft=-1, back=-1, hem=-1); up = dict(tuft=1, back=1, hem=2); go = dict(tuft=-1, back=-2, hem=-3, face='shout', legs=LUNGE)
PLANT = (12, -5)
def stand(): return None, None, PLANT, 0

ATT = {
 'punch': frames(
  dict(body=(-1, 2), lean=2, hn=(8, -36), ho=(19, -41), legs=G0, ll=LEG, **back),
  dict(body=(-4, 0), lean=0, hn=(1, -36), ho=(18, -43), legs=G1, ll=LEG, **back),
  dict(body=(-6, 0), lean=-2, hn=(-4, -35), ho=(17, -43), legs=C0, ll=LEG, tuft=1, back=1, hem=1),
  dict(body=(-7, 1), lean=-3, hn=(-6, -34), ho=(16, -43), legs=C0, ll=LEG, tuft=1, back=0, hem=1),
  dict(body=(5, 3), lean=4, tw=3, hn=(24, -36), ho=(17, -37), os=-5, streak=1, **go),
  dict(body=(10, 6), lean=7, tw=4, hn=(35, -35), ho=(15, -33), os=-7, streak=1, **go),
  dict(body=(11, 7), lean=8, tw=4, hn=(34, -33), ho=(16, -32), os=-7, **{**go, 'tuft': 1, 'back': 1, 'hem': 1}),
  dict(body=(5, 3), lean=4, tw=1, hn=(18, -36), ho=(22, -36), legs=PUSH, **up),
  dict(body=(-2, 0), lean=0, hn=(9, -37), ho=(18, -42), legs=COVER, ll=LEG, tuft=1, back=1, hem=1),
  dict(body=(0, 1), lean=0, hn=(10, -38), ho=(20, -41), legs=FEET, tuft=-1, hem=-1)),
 # a front push kick: the standing foot stays at PLANT, hip is where the kicking leg starts from the middle of the hips
 'kick': frames(
  dict(body=(-1, 2), lean=2, hn=(8, -36), ho=(19, -40), legs=G0, ll=LEG, **back),
  dict(body=(4, 1), lean=4, hn=(12, -35), ho=(22, -39), legs=(heel(-7, 26), 26, PLANT, 0), **back),
  dict(body=(6, -1), lean=1, hn=(9, -37), ho=(21, -42), legs=stand(), kick=dict(hip=-1, far=4, foot=(8, -14), turn=34), **up),
  dict(body=(7, -3), lean=-3, hn=(5, -38), ho=(18, -43), legs=stand(), kick=dict(hip=1, far=3, foot=(21, -22), turn=-26), tuft=1, back=1, hem=1),
  dict(body=(9, -4), lean=-6, tw=-1, hn=(-3, -30), ho=(15, -43), face='shout', legs=stand(), kick=dict(hip=3, far=2, foot=(30, -29), turn=-62), tuft=-1, back=-1, hem=-2),
  dict(body=(11, -4), lean=-9, tw=-2, hn=(-9, -28), ho=(13, -43), face='shout', legs=stand(), kick=dict(hip=4, far=1, foot=(37, -33), turn=-84), kicks=1, tuft=-1, back=-1, hem=-3),
  dict(body=(11, -4), lean=-9, tw=-2, hn=(-10, -29), ho=(13, -42), face='shout', legs=stand(), kick=dict(hip=4, far=1, foot=(36.5, -32), turn=-80), tuft=1, back=1, hem=1),
  dict(body=(7, -2), lean=-4, hn=(2, -34), ho=(17, -42), legs=stand(), kick=dict(hip=1, far=3, foot=(18, -18), turn=-14), **up),
  dict(body=(4, 1), lean=1, hn=(9, -36), ho=(21, -40), legs=((-4, -8), 14, PLANT, 0), tuft=1, back=1, hem=1),
  dict(body=(0, 1), lean=0, hn=(10, -38), ho=(20, -41), legs=FEET, tuft=-1, hem=-1)),
 # a weapon that turns over in the air lies back on the arm (a), a spear stays level (al)
 'throw': frames(
  dict(body=(-1, 2), lean=2, hn=(-5, -28), a=-62, al=-30, hf=(18, -30), ho=(18, -31), legs=G0, ll=LEG, ao=-60, **back),
  dict(body=(-4, 0), lean=-1, hn=(-15, -41), a=-104, al=-20, hf=(20, -34), ho=(20, -38), legs=((-13.5, -5), 0, (10, -8), 6), ll=LEG, ao=-62, behind=1, **back),
  dict(body=(-7, -1), lean=-4, hn=(-19, -50), a=-136, al=-14, hf=(16, -40), ho=(17, -44), legs=C1, ll=LEG, ao=-44, behind=1, **up),
  dict(body=(-8, 0), lean=-5, hn=(-21, -49), a=-144, al=-14, hf=(16, -39), ho=(16, -43.5), legs=((-14, -5), 0, (6, -14), 14), ll=LEG, ao=-44, behind=1, tuft=1, back=0, hem=1),
  dict(body=(4, 1), lean=3, tw=3, hn=(7, -57), a=-84, al=-6, hf=(16, -30), ho=(10, -33), os=-4, ao=60, behind=1, **go),
  dict(body=(9, 5), lean=8, tw=4, hn=(34, -39), a=-20, hf=(18, -25), ho=(0, -28), os=-7, farback=1, ao=140, near_open=1, gone=1, **go),
  dict(body=(11, 8), lean=11, tw=4, hn=(29, -23), a=25, hf=(18, -23), ho=(0, -25), os=-7, farback=1, ao=140, gone=1, **{**go, 'tuft': 1, 'back': 1, 'hem': 1}),
  dict(body=(5, 3), lean=4, tw=1, hn=(14, -21), a=20, hf=(21, -35), ho=(15, -28), legs=PUSH, ao=-40, gone=1, **up),
  dict(body=(0, 1), lean=0, hn=(3, -26), a=0, hf=(19, -34), ho=(16, -28), ao=-60, gone=1, tuft=-1, hem=-1)),
 # a crossbow: hf is the hand under the stock, the other stays on the trigger unless hn is given. draw: the string, bolt: on the track
 'aim': frames(
  dict(body=(-1, 1), lean=1, hf=(19, -32), a=8, legs=FEET, **back),
  dict(body=(-2, 0), lean=0, hf=(20.5, -39), a=2, legs=FEET, **back),
  dict(body=(-2, -1), lean=1, tilt=7, hf=(20.5, -42), a=0, legs=FEET, tuft=1),
  dict(body=(-2, -1), lean=1, tilt=8, hf=(20.5, -42), a=0, legs=FEET),
  dict(body=(-2, -1), lean=1, tilt=8, hf=(20.5, -42), a=0, legs=FEET),
  dict(body=(-4, -1), lean=-2, hf=(16.5, -44), a=-7, draw=0, shot=1, legs=FEET, tuft=-1, back=-2, hem=-1),
  dict(body=(-4, 0), lean=-2, hf=(17, -43), a=-4, draw=0, legs=FEET, tuft=1, back=1),
  dict(body=(-2, 0), lean=0, hf=(18.5, -39), a=2, draw=0, legs=FEET, tuft=1),
  dict(body=(-1, 0), lean=0, hf=(18, -32), a=10, draw=0, legs=FEET, tuft=-1),
  dict(body=(0, 1), lean=0, hf=(18, -28), a=15, draw=0, hem=-1)),
 'reload_aim': frames(
  dict(body=(0, 2), lean=3, hf=(19, -24), a=42, draw=0, legs=FEET, **back),
  dict(body=(1, 6), lean=8, tw=2, hf=(18.5, -18), a=74, draw=0, reach=(-1, 0), legs=FEET, tuft=-1, back=-1, hem=-1),
  dict(body=(1, 6), lean=9, tw=3, hf=(18.5, -17), a=76, draw=0, reach=(1, -1), legs=FEET, tuft=0, back=-1),
  dict(body=(-1, 3), lean=4, tw=1, hf=(18, -19), a=76, draw=.7, reach=(-6, -1), face='wince', legs=FEET, **up),
  dict(body=(-2, 1), lean=0, hf=(17, -22), a=68, draw=1, reach=(-9, -1), face='wince', legs=FEET, tuft=1, back=1),
  dict(body=(0, 1), lean=2, hf=(18, -26), a=30, draw=1, hn=(-7, -23), legs=FEET, tuft=-1),
  dict(body=(0, 1), lean=3, hf=(18, -28), a=18, draw=1, bolt=1, reach=(-3, -3), legs=FEET),
  dict(body=(0, 1), lean=2, hf=(18, -28), a=16, draw=1, bolt=1, reach=(-7, -3), legs=FEET),
  dict(body=(0, 1), lean=1, hf=(18, -27.5), a=16, draw=1, bolt=1, hem=-1)),
 'snap': frames(
  dict(body=(-1, 1), lean=1, hn=(3, -30), a=-14, hf=(18, -31), ho=(17, -28), ao=-60, legs=FEET, **back),
  dict(body=(-2, 0), lean=0, hn=(9, -37), a=-6, hf=(17, -33), ho=(15, -27), ao=-62, legs=FEET, **back),
  dict(body=(-1, 0), lean=0, tw=4, hn=(16, -42), a=0, hf=(16, -33), ho=(12, -25), ao=-56, legs=FEET, tuft=1),
  dict(body=(-1, 0), lean=0, tw=4, hn=(16.4, -42), a=0, hf=(16, -33), ho=(12, -25), ao=-56, legs=FEET),
  dict(body=(-1, 0), lean=0, tw=4, hn=(16.4, -42), a=0, hf=(16, -33), ho=(12, -25), ao=-56, legs=FEET),
  dict(body=(-3, 0), lean=-2, tw=3, hn=(12, -46), a=-18, draw=0, shot=1, hf=(16, -32), ho=(11, -25), ao=-60, legs=FEET, tuft=-1, back=-2, hem=-1),
  dict(body=(-3, 0), lean=-2, tw=3, hn=(12, -44), a=-11, draw=0, hf=(16, -32), ho=(11, -25), ao=-60, legs=FEET, tuft=1, back=1),
  dict(body=(-1, 0), lean=0, tw=1, hn=(11, -38), a=-6, draw=0, hf=(17, -32), ho=(14, -26), ao=-60, legs=FEET, tuft=1),
  dict(body=(-1, 0), lean=0, hn=(7, -31), a=-12, draw=0, hf=(18, -32), ho=(16, -27), ao=-62, legs=FEET, tuft=-1),
  dict(body=(0, 1), lean=0, hn=(4, -28), a=-17, draw=0, hf=(19, -32), ho=(17, -27), ao=-64, hem=-1)),
 'reload_snap': frames(
  dict(body=(0, 1), lean=2, hn=(4, -28), a=-10, draw=0, ho=(18, -29), legs=FEET, **back),
  dict(body=(0, 2), lean=4, hn=(3, -30), a=-8, draw=0, ho=(13, -33), legs=FEET, **back),
  dict(body=(0, 2), lean=4, hn=(4, -30), a=-8, draw=0, ho=(11, -33), legs=FEET),
  dict(body=(-1, 1), lean=2, hn=(6, -30), a=-10, draw=.6, ho=(9, -33), face='wince', legs=FEET, **up),
  dict(body=(-1, 1), lean=1, hn=(7, -30), a=-10, draw=1, ho=(7, -33), face='wince', legs=FEET, tuft=1, back=1),
  dict(body=(0, 1), lean=2, hn=(5, -29), a=-12, draw=1, ho=(12, -21), legs=FEET, tuft=-1),
  dict(body=(0, 1), lean=3, hn=(4, -29), a=-12, draw=1, bolt=1, ho=(12, -33), legs=FEET),
  dict(body=(0, 1), lean=2, hn=(4, -28), a=-14, draw=1, bolt=1, ho=(15, -30), legs=FEET),
  dict(body=(0, 1), lean=1, hn=(4, -28), a=-17, draw=1, bolt=1, ho=(17, -27), hem=-1)),
}
for k in ('punch', 'kick'):
    for q in ATT[k]: q.setdefault('a', 0)
# clips beside the attack: hundredths of a second for each picture, and the picture that lands or lets go
CLIPS = {'kick': ((7, 6, 7, 16, 4, 10, 12, 10, 12, 9), 5), 'throw': ((6, 7, 9, 9, 4, 12, 10, 9, 8), 5), 'reload': ((8, 9, 9, 12, 10, 9, 10, 9, 8), 7)}
REST = {'guard': dict(body=(0, 1), lean=1, hn=(10, -38), a=0, ho=(20, -41), hf=(20, -41), legs=FEET, ll=LEG), 'aim': dict(body=(0, 1), lean=1, hf=(18, -27), a=16)}
WAIT = {'guard': [(9, -37, 0), (7, -37, 0), (5, -37, 0), (4, -37, 0), (4, -35, 0), (5, -33, 0), (5, -33, 0), (8, -35, 0), (10, -38, 0)],
        'aim': [(18, -26, 20), (17, -25, 26), (16, -25, 30), (15, -25, 30), (18, -23, 32), (20, -21, 34), (20, -21, 34), (19, -23, 28), (18, -26, 18)]}
TRIGGER = -11      # along the stock from the leading hand
# the side run of the field (body5, hero.frames): height of the hips, then for the near and the far leg the ankle from its hip, its height and the turn of the foot
RUN = [(26.0, (-15.7, -13.9, 95), (6.8, -5.7, -39)), (24.1, (-10.6, -14.7, 95), (0.0, -4.6, 0)), (24.9, (-1.3, -14.2, 51), (-9.0, -5.6, 10)), (27.2, (4.0, -11.3, -5), (-12.4, -6.9, 82)), (28.0, (5.9, -10.5, -27), (-13.4, -10.7, 78)), (27.5, (7.2, -8.2, -36), (-14.6, -12.7, 88)), (26.0, (6.8, -5.7, -39), (-15.7, -13.9, 95)), (24.1, (0.0, -4.6, 0), (-6.4, -15.0, 92)), (24.9, (-9.0, -5.6, 10), (-0.6, -14.3, 48)), (27.2, (-12.4, -6.9, 82), (3.1, -11.8, 1)), (28.0, (-13.4, -10.7, 78), (6.0, -10.4, -27)), (27.5, (-14.6, -12.7, 88), (7.5, -8.0, -37))]
# how each stance carries what it holds in the run: near hand, weapon, far hand, all from the ready stance, and how much they give with a step
CARRY = {'one': ((2, 2), 7, (1, 2), 1.), 'two': ((1, 2), 2, (0, 0), .6), 'pole': ((2, 2), 4, (0, 0), .6), 'bow': ((2, 2), 3, (1, 2), .8), 'aim': ((2, 2), 4, (1, 2), .6), 'guard': ((-1, 3), 0, (-1, 3), 2.2)}

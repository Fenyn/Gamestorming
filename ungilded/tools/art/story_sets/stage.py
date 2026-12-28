"""First draft of the staging: puts the stage cues into c1_court, c2_tavern, c2_after and c3_cell (.tres).
It changes no line and keeps the comments. Running it again replaces every cue whose id starts with "cue_", so once
the cues have been changed in the editor, change them there and leave this alone.
Run: python tools/art/story_sets/stage.py"""
import math, pathlib, re, sys
ROOT = pathlib.Path(__file__).parents[3]
CUTSCENE = "res://scripts/story/cutscene/"
SCRIPTS = {"TextPlacement": "res://scripts/story/"}
# Metres per second at which each walk's planted foot stays in place (EaseMoveSpeed of the sprite, WalkSpeeds of the guards).
# A walk without a pace of its own moves at it. Long ways are cut: the actor is placed near the mark as the shot changes.
SPEED = {"player_bound": .67, "player_chained": .42, "magistrate": .58, "friend_captive": .73, "father": .91, "mother": .89,
         "cleric": .84, "stranger": 1.2, "guard": .98, "guard_two": 1.08, "post_one": 1.13, "post_two": 1.13, "clerk": .92}
# Seen from behind, the Player's tied hands do not show, so he stands sideways to the camera and not with his back to it.
N, S, E, W = (0, -1), (0, 1), (1, 0), (-1, 0)


def val(x):
    if isinstance(x, bool): return "true" if x else "false"
    if isinstance(x, str): return f'&"{x}"'
    if isinstance(x, tuple):
        kind = {2: "Vector2", 3: "Vector3"}[len(x)]
        return f"{kind}({', '.join(f'{a:g}' for a in x)})"
    return f"{x:g}"


class Cue:
    def __init__(self, kind, **fields):
        self.kind, self.fields = kind, {k: x for k, x in fields.items() if x is not None}


def i2(t): return f"Vector2i({t[0]}, {t[1]})"
class Raw(str): pass
def at(who, tile, facing=W, offset=None, delay=None): return Cue("PlaceCue", Actor=who, Tile=Raw(i2(tile)), Facing=Raw(i2(facing)), Offset=offset, Delay=delay)
def walk(who, *path, face=None, pace=None, wait=None, delay=None, keep=None, stop=None, clip=None):
    if pace is None and who in SPEED: pace = round(1 / SPEED[who], 3)
    return Cue("WalkCue", Actor=who, Path=Raw(f"Array[Vector2i]([{', '.join(map(i2, path))}])"), EndFacing=Raw(i2(face)) if face else None,
        SecondsPerTile=pace, Clip=clip, KeepFacing=keep, EndOffset=stop, Wait=wait, Delay=delay)
def face(who, to, delay=None):
    return Cue("FaceCue", Actor=who, Delay=delay, **({"Toward": to} if isinstance(to, str) else {"Facing": Raw(i2(to))}))
def shot(x, z, dist, pitch=18, yaw=0, height=.75, seconds=0., shift=None, delay=None, wait=None, blur=None):
    """Look at the room point x, z in metres."""
    return Cue("ShotCue", Tile=(x - .5, z - .5), Height=height, Yaw=yaw, Pitch=pitch, Distance=dist, Seconds=seconds, Shift=shift if shift else (0, round(-.058 * dist, 3)), Delay=delay, Wait=wait, BlurPast=blur)
def emote(who, e, delay=None, hold=None): return Cue("EmoteCue", Actor=who, Emote=Raw(str(["Exclaim", "Alarm", "Question", "Ellipsis", "Sweat", "Anger"].index(e))), Delay=delay)
def lie(who, pose, delay=None): return Cue("LieCue", Actor=who, Pose=Raw(str(["Up", "Out", "Awake"].index(pose))), Delay=delay)
def gone(who, delay=None): return Cue("HideCue", Actor=who, Delay=delay)
def shiver(who, seconds, delay=None): return Cue("ShiverCue", Actor=who, Seconds=seconds, Delay=delay)
def piece(name, move=None, turn=None, seconds=None, delay=None, energy=None, tremble=None, wait=None, show=None, swing=None):
    return Cue("PieceCue", Piece=name, Swing=swing, Move=move, Turn=turn, Seconds=seconds, Delay=delay, Energy=energy, Tremble=tremble, Wait=wait, Show=show)
def pose(who, clip, delay=None, along=None, otherwise=None, marks=None, stays=None, start=None, still=None):
    """A clip of the actor's own. `along` plays with it, `otherwise` while the art lacks it; their delays count from the pose.
    `marks` holds cues for frames of the clip (-1 its end), and `stays` keeps the last frame. A clip that hands over to the actor's
    next pose at its end keeps its last frame too, or the plain stand shows for one picture in between."""
    if stays is None and marks and any(c.kind == "PoseCue" and c.fields["Actor"] == who and "Delay" not in c.fields for c in marks.get(-1, [])): stays = True
    return Cue("PoseCue", Actor=who, Clip=clip, Delay=delay, Stays=stays, From=start, Still=still, With=along, Otherwise=otherwise,
        Marks=[Cue("PoseMark", Frame=Raw(str(n)), Cues=cues) for n, cues in marks.items()] if marks else None)
def length(folder, clip, otherwise=0.):
    """Seconds of a clip as its frames.tres has it now, so that the staging waits as long as the art does. Run this again after new art."""
    path = ROOT / f"assets/sprites/npcs/{folder}/frames.tres"
    found = re.search(r'"frames": \[((?:(?!"frames").)*?)\],\s*"loop": \w+,\s*"name": &?"%s",\s*"speed": ([\d.]+)' % clip, path.read_text(encoding="utf8"), re.S) if path.exists() else None
    return round(sum(map(float, re.findall(r'"duration": ([\d.]+)', found[1]))) / float(found[2]), 2) if found else otherwise
def frames(folder, clip):
    """How many pictures a clip has, nought while the art lacks it."""
    path = ROOT / f"assets/sprites/npcs/{folder}"
    return len([p for p in path.glob(f"{clip}_*.png") if re.fullmatch(clip + r"_\d+", p.stem)])
def spot(x, z):
    """A point in metres as its tile and the way from the tile's centre."""
    return (int(x // 1), int(z // 1)), (round(x % 1 - .5, 3), round(z % 1 - .5, 3))
def put(who, x, z, facing=W, delay=None):
    tile, off = spot(x, z)
    return at(who, tile, facing, off, delay)
def go(who, *points, face=None, speed=None, wait=None, delay=None, keep=None):
    """A walk through points in metres, from wherever the person stands. The step rate follows the speed, so the feet stay planted."""
    walk = Cue("WalkCue", Actor=who, Points=Raw("Array[Vector2]([" + ", ".join(f"Vector2({x:g}, {z:g})" for x, z in points) + "])"),
        EndFacing=Raw(i2(face)) if face else None, SecondsPerTile=round(1 / (speed or SPEED.get(who, 1.)), 3), KeepFacing=keep, Wait=wait, Delay=delay)
    walk.points = points
    return walk
def stumbles(who, start, end, facing=E, delay=None):
    """The clip `stumble`, drawn on the spot, with the body carried from start to end on its pictures. Its feet want .36 m."""
    shares = {1: .1, 2: .36, 3: .65, 4: .84, 5: 1.}
    return pose(who, "stumble", delay, marks={n: [put(who, start[0] + (end[0] - start[0]) * k, start[1] + (end[1] - start[1]) * k, facing)] for n, k in shares.items()},
        otherwise=[go(who, end, face=facing, speed=1.3, keep=True)])
def both(row, first, second, x, z, facing=E, seconds=None, delay=None):
    tile, off = spot(x, z)
    return pair(row, first, second, tile, off, facing, seconds, delay)
def pair(row, first, second, tile, offset, facing=E, seconds=None, delay=None):
    """One picture of both, at the middle between them. Nothing shows until the row's file exists."""
    return Cue("PairCue", Pair=row, First=first, Second=second, Tile=Raw(i2(tile)), Offset=offset, Facing=Raw(i2(facing)), Seconds=seconds, Delay=delay)
def clink(delay): return Cue("SoundCue", Sound=Raw('ExtResource("stage_clink")'), Delay=delay)
def snd(name, delay=None): return Cue("SoundCue", Sound=Raw(f'ExtResource("stage_snd_{name}")'), Delay=delay)   # a file of assets/audio/sfx
def beat(seconds): return Cue("StageCue", Delay=seconds, Wait=True)


def court(arms=True):
    """Everything in metres. The room is 13 x 11, the doors in the west wall at z 6.2 to 7.4, the platform north of z 3.9 with its steps at
    x 4.6 to 8.4, the Magistrate's desk on it at x 5.0 to 8.0 and z 2.4 to 3.1. MARK is the captive's place on the carpet.
    Everybody is drawn from the side, so the trial runs from left to right: the Guard behind the Player, the Player looking right, and the
    Magistrate on the right half of the platform looking left and down at the Player. After line 19 it is the other way round.
    The Guard stands .36 m behind the Player, where the joined pictures have the two (hold_back: Guard -.28, Player +.08 from its middle).
    Nobody jumps: everyone is put down once, and whoever is sent out waits in the passage behind the doors until called back.
    The review behind this: design/world/refs_court_tavern_cell/COURT_REVIEW.md."""
    MARK, NEAR = (6.2, 6.0), (5.84, 6.0)       # the Player, and the Guard behind
    DESK, STEPS, SIDE = (7.15, 2.0), (7.3, 3.6), (5.25, 3.5)      # the Magistrate behind the desk, on the steps, and at their west end
    TABLE, READY = (8.98, 5.1), (4.95, 5.2)      # the evidence table, and the halberdier once the Player has surged
    FLANK = (7.6, 5.5)     # the Captain on the Player's other side from line 8 on, left of the Magistrate, so that he leaves without crossing anybody
    LAST, GRIP, HALT, IRONS = (6.35, 5.95), (6.71, 5.95), (4.5, 5.75), (5.75, 5.95)      # from line 17 on: the Player, the Guard behind, and the Captain, who halts and later closes in as far as `fasten` wants it
    # A clip that has run once stands on its last picture, so the second hold has a row of its own in story_cast.tres.
    held = lambda x, z, way, delay, row="hold_back": both(row, "guard", "player_bound", x, z, way, length("hold_back", "play", 1.18), delay)
    door = lambda t, opens=True, seconds=.3: [piece("DoorNorth", turn=(0, -90 if opens else 0, 0), seconds=seconds, delay=t), piece("DoorSouth", turn=(0, 90 if opens else 0, 0), seconds=seconds, delay=t), piece("DoorLight", energy=9. if opens else 0., seconds=seconds, delay=t)]
    LAID = dict(move=(.17, 0, .05), turn=(0, -20, 0))      # how the dagger lies once it has been thrown back
    LAY = 3                 # the picture of the Captain's `lay` on which the hand is on the table, .72 m ahead
    END = (8.36, 2.75)      # the east end of the desk, where the fist comes down on it
    out = [(.9, 6.75), (-.6, 6.8)]
    lines = {
        # The room at work and the Magistrate at the window. The doors; the clerk's pen stops; the Magistrate does not turn.
        1: [put("magistrate", 6.5, 1.0, E), pose("magistrate", "stand_back"), put("clerk", 1.8, 5.1, E), pose("clerk", "write"), piece("Quill", show=False), put("post_one", 4.3, 4.55, E), put("post_two", .75, 5.6, E),
            put("guard_two", -.7, 6.8, E), put("player_bound", -1.525, 6.79, E), put("guard", -2.628, 6.79, E),
            shot(6.7, 3.9, 14.6, 19, 0, 1.2), shot(6.2, 4.0, 13.8, 19, 0, 1.2, 2.4, delay=.05),
            shot(1.6, 6.5, 7.2, 13, 40, .8, delay=1.8), *door(2.0), snd("metal_metal_slam_01_20", 2.0), snd("metal_wood_misc_08_12", 2.12), Cue("QuakeCue", Amplitude=.03, Seconds=.35, Dust=False, Delay=2.12), pose("clerk", "stand", 2.2), face("clerk", W, 2.3), emote("clerk", "Exclaim", 2.3),
            go("guard_two", (1.2, 6.75), (3.6, 6.1), (8.2, 5.35), (8.9, 5.0), face=W, delay=2.2),
            go("player_bound", (1.86, 6.79), face=E, speed=1.106, delay=2.3), go("guard", (1.18, 6.79), face=E, speed=1.303, delay=2.2),
            # The one shove, one picture of both with its middle at x 1.4, seen square. It starts on the Guard's first walk picture at x 1.02 and the Player's second at x 1.46, and it ends
            # with them standing at x 1.18 and 1.86. The walks end there behind it. A walk's length sets its picture: .7236 m a round for the Player, .9016 m for the Guard. The hands land after .18 s.
            shot(1.5, 6.6, 5.4, 14, 0, .8, delay=4.1), shot(1.9, 6.6, 4.9, 14, 0, .8, 1.6, delay=4.15),
            both("shove_in", "guard", "player_bound", 1.4, 6.79, E, .9, 5.), snd("kimpact_impactsoft_heavy_001_20", 5.18),
            # The Guard closes up to .36 m behind the Player and stays there.
            shot(3.7, 5.8, 8.8, 16, 8, .85, delay=6.05), shot(6.0, 5.5, 9.4, 17, -2, .85, 3.8, delay=6.1),
            go("player_bound", (3.2, 6.35), MARK, face=E, speed=1., delay=5.97), go("guard", (2.84, 6.42), NEAR, face=E, speed=1.08, delay=5.97), beat(9.)],
        2: [shot(6.5, 2.1, 6.2, 13, 4, 1.42, shift=(0, -.15)), shot(6.5, 2.0, 5.6, 13, 4, 1.42, 5., (0, -.15), .05), face("clerk", E), pose("clerk", "write")],
        # Nobody answers. Then the Magistrate whirls round, comes up to the desk and looks down at the Player.
        3: [shot(6.1, 6.1, 6.2, 14, -8, .84), shot(6.1, 6.1, 5.9, 14, -8, .84, 1.8, delay=.05), emote("player_bound", "Ellipsis", .5),
            shot(6.8, 2.3, 6.6, 12, 3, 1.4, shift=(0, -.15), delay=1.9), pose("magistrate", "stand", 2.2), go("magistrate", (6.9, 1.6), DESK, face=W, speed=1., delay=2.3), snd("kimpact_footstep_wood_001_20", 3.3), emote("magistrate", "Anger", 3.4), beat(3.6)],
        # On "a map", the Captain lays it on the table and turns back to the trial.
        4: [shot(6.1, 6.1, 6.1, 14, -8, .84), shot(6.1, 6.1, 5.8, 14, -8, .84, 2., delay=.05), shot(9.5, 5.0, 4.8, 24, 4, .55, delay=2.1), face("guard_two", E, 1.8), pose("guard_two", "lay", 2.2, marks={LAY - 1: [piece("Map", (0, .05, 0), (0, -6, 0), 0.)], LAY: [piece("Map", seconds=.08), snd("krpg_bookflip2_20")]},
            otherwise=[piece("Map", (-.12, .3, 0), (0, -14, 0), 0., .05), piece("Map", seconds=.35, delay=.1), snd("krpg_bookflip2_20", .15)]), face("guard_two", W, 3.3)],
        5: [face("guard_two", W), shot(6.8, 2.4, 5.5, 12, -2, 1.3, shift=(0, -.2)), shot(6.7, 2.4, 5.2, 12, -2, 1.3, 4., (0, -.2), .05), go("magistrate", (6.75, 1.98), face=W, speed=.7, delay=.2), emote("magistrate", "Question", .4), beat(.7)],
        6: [shot(6.1, 6.1, 6.2, 14, -8, .88), shot(6.15, 6.1, 5.9, 14, -8, .88, 5., delay=.05)],
        # The dagger comes out last. The Magistrate looks over at it, then back at the two before the question.
        7: [shot(9.6, 4.9, 4.6, 22, 0, .6), piece("Map"), face("guard_two", E), pose("guard_two", "lay", .5, marks={LAY - 1: [piece("Dagger", (0, .05, 0), (0, 0, 0), 0.)], LAY: [piece("Dagger", seconds=.04), snd("kimpact_impactmetal_light_001_20", .03)]},
                otherwise=[piece("Dagger", (0, .28, 0), (0, 20, 0), 0., .05), piece("Dagger", seconds=.18, delay=.1), snd("kimpact_impactmetal_light_001_20", .24)]), face("guard_two", W, 1.6),
            face("magistrate", E, .9), shot(6.9, 2.4, 5.6, 11, 6, 1.25, delay=1.7), emote("magistrate", "Ellipsis", 1.9), face("magistrate", W, 2.8), beat(3.)],
        # The Guard's face, to be known again in the tavern. Behind them the Magistrate comes round to the end of the desk.
        8: [piece("Dagger"), go("guard_two", FLANK, face=W, delay=.3), go("magistrate", (7.6, 2.05), (8.36, 2.05), END, face=W, speed=.9, delay=.2), shot(5.9, 6.0, 4.3, 11, -8, .88), shot(6.0, 6.0, 3.6, 10, -8, .93, 5., delay=.05), beat(.6)],
        # The Player surges at the Magistrate, the Guard holds on, and the halberdier comes closer. The Captain's turn to step in is line 21.
        9: [emote("player_bound", "Alarm"), shot(6.4, 6.0, 5.9, 14, 2, .85), shot(6.6, 5.9, 6.3, 14, 2, .85, 1.6, delay=.3), held(MARK[0] - .08, MARK[1], E, .35), snd("kimpact_impactsoft_heavy_001_20", .56), go("post_one", READY, face=E, speed=1.13, delay=.6), beat(.6)],
        # The desk is struck. Everybody in the room feels it.
        10: [shot(6.9, 4.0, 9.7, 14, 0, .95, shift=(0, -.85)), go("guard_two", FLANK, face=W), go("post_one", READY, face=E, speed=1.13), pose("magistrate", "slam", .15), *(lambda t: [snd("kimpact_impactpunch_heavy_001_20", t), snd("metal_wood_misc_08_12", t), Cue("QuakeCue", Amplitude=.09, Seconds=.55, Dust=False, Delay=t), shot(6.9, 3.9, 9.1, 14, 0, .95, .18, (0, -.8), t),
             piece("DeskCandle", (.03, .09, 0), (0, 0, 9), .07, t), piece("DeskCandle", seconds=.3, delay=t + .1), piece("DeskLight", energy=.5, seconds=.05, delay=t), piece("DeskLight", energy=2.4, seconds=1.3, delay=t + .35),
             piece("Quill", (-.06, .2, 0), (0, 0, 20), 0., t), piece("Quill", (.14, 0, .06), (0, 30, -70), .2, t + .03), pose("clerk", "stand", t), emote("magistrate", "Anger", t + .05), pose("player_bound", "flinch", t + .02), beat(t + .12)])(.425)],
        # The shock holds. Then the room empties, all but the Guard, and the Magistrate comes round the desk to the steps. The Captain passes behind the Player and the Guard, who speaks next.
        11: [shot(6.5, 5.3, 8.9, 16, -3, .85, 2.2, delay=.5), beat(1.6), go("magistrate", (8.28, 3.3), STEPS, face=W, speed=.9, delay=1.6),
            *door(2.6, seconds=.7), go("clerk", (1.32, 5.25), (1.4, 6.0), *out, (-2.6, 6.4), speed=1., delay=1.8), go("post_one", (3.7, 5.75), (1.3, 6.6), *out, (-2.6, 7.), delay=2.3), go("guard_two", (7.0, 5.0), (5.0, 4.95), (3.5, 6.2), (1.6, 6.8), *out, (-1.3, 6.6), speed=1.4, delay=1.5)],
        # One step to the side, so that the open hand has room beside the Player.
        12: [go("guard", (5.75, 5.7), face=E, delay=.1), pose("guard", "protest", .7), shot(6.3, 5.2, 7.4, 15, -4, .9, 1.4), beat(.7)],
        13: [face("magistrate", W), emote("magistrate", "Anger"), pose("magistrate", "order", .2), snd("kimpact_footstep_wood_002_20"), shot(6.6, 4.4, 7.2, 13, -3, .95, shift=(0, -.95)), shot(6.6, 4.4, 6.8, 13, -3, .95, 4., (0, -.9), .05)],
        14: [go("guard", (5.35, 5.9), face=E, keep=True, speed=.9), shot(5.4, 6., 6.8, 15, -4, .8, 1.2), shot(5.0, 6., 7.8, 16, -4, .8, 2.4, delay=1.5), beat(.6), go("guard", (3.6, 6.5), *out, (-.95, 7.15), speed=1.35, delay=1.2)],
        # The doors shut on the two of them. The Player stays where they left him. The Magistrate goes to the table and lifts the blade.
        15: [shot(4.9, 4.4, 13.6, 19, -8, 1.), shot(6.0, 4.3, 13., 19, -8, 1.1, 5., delay=.05), go("post_two", (.95, 6.4), (-.75, 6.4), delay=1.9),
             *door(3.7, False, .55), snd("metal_metal_slam_01_20", 4.2), go("magistrate", (7.6, 4.3), TABLE, face=E, speed=.9, delay=3.2),
             shot(8.9, 5.0, 6.2, 16, 4, .8, delay=5.8), pose("magistrate", "take_blade", 7.8, marks={3: [snd("kimpact_impactmetal_light_003_20")], 4: [piece("Dagger", show=False)], -1: [pose("magistrate", "blade")]}), shot(9.2, 5.0, 4.6, 14, 3, .9, 2.4, delay=7.5), beat(8.8)],
        16: [piece("Dagger", show=False), pose("magistrate", "blade"), emote("player_bound", "Exclaim"), go("player_bound", (6.6, 5.95), face=E, speed=.7, delay=.2), shot(6.6, 6., 5.8, 14, -6, .87), shot(6.7, 5.95, 5.5, 14, -6, .87, 2.2, delay=.05)],
        # The Magistrate turns with the blade in the hand, and the Player gives half a step.
        17: [face("magistrate", W), go("player_bound", LAST, face=E, keep=True, speed=.7, delay=.35), shot(7.8, 5.4, 6.8, 13, 8, .8), shot(7.9, 5.4, 6.4, 13, 8, .8, 8., delay=.05)],
        # Thrown back on the table. The Magistrate says the rest in front of the Player and crosses to the steps in line 19.
        18: [face("magistrate", E), pose("magistrate", "throw_blade", .3, marks={4: [piece("Dagger", (.05, .23, 0), (0, 0, 8), 0.), piece("Dagger", LAID["move"], LAID["turn"], .18, .02), snd("kimpact_impactmetal_medium_001_20", .18)]}), beat(1.1),
             go("magistrate", (7.45, 5.4), face=W, speed=.8, delay=1.1), shot(7.6, 5.4, 7., 14, 5, .85), shot(7.1, 5.5, 6.4, 14, 5, .85, 3.2, delay=1.)],
        19: [piece("Dagger", LAID["move"], LAID["turn"]), go("magistrate", (7.1, 4.6), (6.3, 3.6), SIDE, face=W, speed=.95, delay=.2), face("player_bound", W, 1.9), shot(6.4, 5.8, 5.9, 14, -8, .8), shot(6.3, 5.8, 5.5, 14, -8, .8, 4., delay=.05)],
        # The Captain stops before the Player, the Guard goes round on the camera's side and stands behind.
        20: [go("magistrate", SIDE, face=W, speed=.9, delay=.2), face("player_bound", W), shot(5.0, 4.9, 11.4, 17, 4, 1.), *door(.7), snd("krpg_dooropen_1_20", .6), go("guard_two", (-.6, 6.78), (.9, 6.6), HALT, face=E, speed=1.6, delay=.7), go("guard", (-.6, 7.1), (.9, 7.1), (5.6, 6.8), (6.75, 6.6), GRIP, face=W, speed=1.7, delay=.7), beat(.4)],
        # The Player surges at the Magistrate. The Guard holds on from behind and the Captain closes in from the front, and that ends the line.
        21: [go("guard", GRIP, face=W, speed=1.7, wait=True), go("guard_two", HALT, face=E, speed=1.6), face("magistrate", E, .5), emote("player_bound", "Alarm"), face("player_bound", W), shot(6.0, 5.0, 7.4, 14, -5, .85), held(LAST[0] + .08, LAST[1], W, .7, "hold_back_again"), snd("kimpact_impactsoft_heavy_001_20", .91), snd("kimpact_impactmetal_light_000_20", .8),
             go("guard_two", IRONS, face=E, speed=1.45, delay=1.3), beat(.7)],
        22: [go("guard_two", IRONS, face=E, speed=1.45, wait=True), go("guard", GRIP, face=W), face("player_bound", W), face("magistrate", E), shot(5.8, 4.6, 7.4, 12, -5, 1.), shot(5.8, 4.5, 6.8, 12, -5, 1.05, 5., (0, -.62), .05)],
    }
    # The irons: under the hands of `fasten`, which cover the wrists from this picture on.
    FASTEN = 3
    swap = [gone("player_bound"), put("player_chained", *LAST, W), snd("kimpact_impactmetal_light_004_20"), snd("lock_lockeddoorhandlejiggle_20", .12)]
    # The Guard stands behind while the Captain closes the irons, goes round behind them and waits. Then the way out in single file: the Magistrate, the Player, the Guard, and the Captain last.
    end = [pose("magistrate", "order"), shot(6.2, 5.2, 6., 13, 0, .85, 1.), pose("guard_two", "fasten", .75, marks={FASTEN: swap}, otherwise=swap),
           go("guard_two", (5.9, 4.95), (7.6, 5.05), face=W, speed=1.35, delay=1.9), go("magistrate", (4.6, 4.7), (3.6, 6.3), *out, face=W, speed=.86, delay=1.5), shot(4.0, 5.0, 12., 18, 5, .95, 4.6, (0, -.3), 3.),
           go("player_chained", (3.6, 6.4), *out, face=W, speed=.68, delay=3.6), go("guard", LAST, (3.6, 6.4), *out, face=W, speed=.68, delay=3.6),
           go("guard_two", (6.4, 5.85), (3.6, 6.4), *out, face=W, speed=.72, delay=4.9), beat(8.4)]
    if arms: end = court_arms(lines, end, MARK, NEAR, LAST, IRONS, HALT, SIDE, out)
    return "court_room", lines, end, 1.2


def court_arms(lines, end, MARK, NEAR, LAST, IRONS, HALT, SIDE, out):
    """The same scene with the Guard's hands on the Player's arm. It changes `lines` and returns the new end. In the game since 2026-12-26.
    `court(arms=False)` is the version before it.
    held_rope and held_irons are people of the set like any other, not pair cues: a pair cue ends with its line and gives the two back where they
    stood before, but these two walk and stay held from line to line. The two single sprites are hidden meanwhile and put down again where the drawing
    has them: the Guard .28 m behind its middle, the Player .08 m before it, both pixel for pixel in the size and place of `hold` 1."""
    where = {1: MARK[0] - .08, 2: LAST[0] + .08}       # the middle of the two in lines 1 to 11, and from line 20 on
    solo = ("guard", "player_bound")
    without = lambda cues, *kinds: [c for c in cues if not (c.kind in kinds and (c.fields.get("Actor") in solo or c.kind == "PairCue"))]
    hides = [gone("guard"), gone("player_bound")]
    late = lambda c, t: Cue(c.kind, **{**c.fields, "Delay": t})
    jerk = snd("kimpact_impactsoft_heavy_001_20")
    # `take` 1 is the two singles on their first pictures, so their loops start where those pictures come round as the hands go on or off.
    # In at the doors: the shove, one step of the Guard to close up, the hands, a moment, and off together at the pace of `walk`.
    first = [c for c in lines[1] if not (c.kind == "WalkCue" and c.fields["Actor"] in solo and c.fields.get("Delay") == 5.97)]
    for c in first:
        if c.kind == "ShotCue" and c.fields.get("Delay") == 6.05: c.fields["Delay"] = 6.85
        elif c.kind == "ShotCue" and c.fields.get("Delay") == 6.1: c.fields.update(Delay=6.9, Seconds=5.)
    lines[1] = first[:-1] + [pose("player_bound", "stand_side", 5.6, start=7), go("guard", (1.5, 6.79), face=E, speed=1.08, delay=5.95), late(hides[0], 6.3), late(hides[1], 6.3),
        put("held_rope", 1.78, 6.79, E, 6.3), pose("held_rope", "take", 6.3), go("held_rope", (3.12, 6.35), (where[1], MARK[1]), face=E, speed=.8, delay=7.), beat(9.45)]
    lines[3] = [c for c in lines[3] if c.kind != "EmoteCue" or c.fields["Actor"] != "player_bound"]
    lines[9] = [c for c in without(lines[9], "PairCue", "EmoteCue") if c.fields.get("Sound") != jerk.fields["Sound"]]
    lines[9].insert(-1, pose("held_rope", "strain", .35, marks={5: [jerk]}))
    # Shouted down, and pressed to his knees as the fist lands. The strain may still be going when somebody clicks on, so line 10 cuts to its last
    # pictures, which are over just before the press begins on `hold` 1. `kneeling` stands with `tied` (story_cast.tres), so whatever is clicked away he kneels.
    DOWN, FREE = .58, .62
    lines[10] = [pose("held_rope", "strain", start=18)] + without(lines[10], "PoseCue")[:-1] + [late(gone("held_rope"), DOWN), put("kneeling", where[1], MARK[1], E, DOWN),
        pose("kneeling", "press_down", DOWN, marks={6: [snd("kimpact_impactsoft_heavy_001_20")]}), beat(DOWN + .06)]      # nobody can click on before the press has begun
    # The hand comes off his shoulder, she stands behind for a moment, and then she steps aside. He stays down, .06 m before the middle, until she comes
    # back for him. Alone on his knees he is `player_kneeling`, a person whose standing clip kneels, so nothing that is clicked away can put him on his
    # feet. `player_pleading` is the same art standing with `kneel_up`, off his heels: a bubble hangs by the standing clip. The two change places on cuts.
    LOW, PLEADS, KNEES = "player_kneeling", "player_pleading", (where[1] + .06, MARK[1])
    lines[12] = [pose("kneeling", "let_go_kneeling", stays=True), pose("guard", "stand_sheathed", start=5),
        late(gone("kneeling"), FREE), put(LOW, *KNEES, E, FREE), put("guard", *NEAR, E, FREE)] + [late(c, round(c.fields["Delay"] + FREE + .05, 2)) if c.fields.get("Delay") else c for c in lines[12]]
    lines[13].append(pose("guard", "look_down", .9, stays=True))
    keeps = lambda n: [c for c in lines[n] if c.fields.get("Actor") != "player_bound" and c.kind != "ShotCue"]
    # He comes up off his heels as he asks, and stays up until the Magistrate's words crush him in line 18. `kneel_up` 1 comes round again there at 2.4 s.
    lines[16] = keeps(16) + [gone(LOW), put(PLEADS, *KNEES, E), pose(PLEADS, "kneel_look_up"), emote(PLEADS, "Exclaim"), shot(6.6, 6., 5.8, 14, -6, .8), shot(6.7, 5.95, 5.5, 14, -6, .8, 2.2, delay=.05)]
    lines[17] = keeps(17) + [shot(7.65, 5.4, 6.8, 13, 8, .8), shot(7.75, 5.4, 6.4, 13, 8, .8, 8., delay=.05)]
    # The Magistrate throws the blade back, comes up to him and stands over him.
    lines[18] = [gone(PLEADS), put(LOW, *KNEES, E), pose(LOW, "kneel_up"), pose(LOW, "kneel_sink", 2.45)] + [c for c in keeps(18) if c.kind != "WalkCue"] + [go("magistrate", (7.0, 5.7), face=W, speed=.85, delay=1.1), shot(7.5, 5.5, 7., 14, 5, .8), shot(6.7, 5.7, 6., 14, 0, .8, 3.2, delay=1.)]
    # He walks round him on the camera's side and stops on the other side, still over him. The Player turns behind the robe at x 6.15, looks up and asks.
    round_him = [(6.8, 6.45), (5.6, 6.5), (5.3, 6.0)]
    TURN = 1.32
    # `stand` only waits until he has arrived, so that the turn keeps step with his walk for somebody who clicks on.
    turns = pose(LOW, "kneel_turn", TURN, marks={-1: [face(LOW, W), pose(LOW, "kneel_look_up", marks={-1: [pose(LOW, "kneel_up")]})]}, stays=True)
    lines[19] = [lines[19][0], pose(LOW, "kneel_alone", start=2), pose("magistrate", "stand", marks={0: [go("magistrate", *round_him, face=E, speed=.95), turns]}),
        shot(6.2, 5.9, 6.2, 14, -6, .8), shot(6.1, 5.9, 5.8, 14, -6, .8, 4., delay=.05), beat(TURN + 1.5)]
    # From here on he looks left, so the middle of the two is on his other side, and everybody who comes stands by that: .19 m left of where he used to stand up.
    where[2] = KNEES[0] + .06
    LAST = (where[2] - .08, MARK[1])
    GRIP, HALT, IRONS = (where[2] + .28, LAST[1]), (LAST[0] - 1.85, 5.8), (LAST[0] - .6, LAST[1])
    hides = [gone("guard"), gone(LOW)]
    # She comes back, stops behind him, takes hold and pulls him to his feet: `up`, the standing clip of `lifted` (kneel_lift.py puts it together).
    # Whoever reads slowly sees that at the end of line 20, everybody else as line 21 begins, before its box opens. A pose of line 20 is left out when somebody
    # clicks on, a walk and a put are not. So the two drawings each go for a walk far outside the room, as fast as the Guard and a little longer: lifted
    # .3 m, held_rope far enough for the clip at the speed of a hurried walk (2.4 m a second). A put ends a walk or waits for it, so both ways lifted
    # appears just after the Guard has arrived, begins its clip as it stops, and held_rope follows when that is over.
    # `face` in line 21 is what hurries the Guard along with the two.
    UP, START = length("kneel_lift", "up"), .3       # the doors open and the two come in at START, on the call
    way = [(-.95, 7.15), (-.6, 7.1), (.9, 7.1), (5.4, 6.8), (6.56, 6.6), GRIP]
    far = sum(math.dist(a, b) for a, b in zip(way, way[1:]))
    arrives = START + far / 1.7
    on, over = round(arrives + .13, 2), round(arrives + .15 + UP, 2)
    away = lambda who, more: [put(who, -30, 7, E), go(who, (-30 + far + more, 7), face=E, speed=1.7, delay=START)]
    hands = lambda delay=None: pose("lifted", "up", delay, marks={0: hides}, stays=True)
    sinks, loop = length("player_bound", "kneel_sink"), [2.4, 1.76, 1.24, .54]        # seconds of `kneel_alone` that are left from each picture on
    phase = min(range(len(loop)), key=lambda k: (on - .05 - sinks - loop[k]) % 2.4)        # its first picture comes round at `on`
    lines[20] = [face(LOW, W), pose(LOW, "kneel_sink", marks={-1: [pose(LOW, "kneel_alone", start=phase)]}), *away("lifted", .3), *away("held_rope", .3 + 2.4 * (UP + .08)), go("magistrate", (5.3, 4.4), SIDE, face=W, speed=.95, delay=.2), shot(5.0, 4.9, 11.4, 17, 4, 1.),
        *[late(c, round(c.fields["Delay"] - .5, 2)) for c in lines[20] if c.kind in ("PieceCue", "SoundCue")], go("guard_two", (-.6, 6.78), (.9, 6.6), HALT, face=E, speed=1.6, delay=START), go("guard", *way[1:], face=W, speed=1.7, delay=START),
        put("lifted", where[2], LAST[1], W, on), hands(on), put("held_rope", where[2], LAST[1], W, over), pose("held_rope", "hold", over, marks={0: [gone("lifted")]}), beat(.4)]
    lines[21] = [face("guard", W), hands(), Cue("FaceCue", Actor="held_rope", Facing=Raw(i2(W)), Wait=True), go("guard_two", HALT, face=E, speed=1.6), face("magistrate", E, .5), shot(5.85, 5.0, 7.4, 14, -5, .85),
        pose("held_rope", "strain", marks={0: [gone("lifted")], 5: [jerk], 14: [go("guard_two", IRONS, face=E, speed=1.45)], -1: [pose("held_rope", "struggle")]}), beat(.4)]
    lines[22] = [*hides, gone("lifted"), go("guard_two", IRONS, face=E, speed=1.45, wait=True), face("magistrate", E), shot(5.65, 4.6, 7.4, 12, -5, 1.), shot(5.65, 4.5, 6.8, 12, -5, 1.05, 5., (0, -.62), .05),
        pose("held_rope", "sag")]       # on the cut, whatever `struggle` was at
    # The irons go on under the Captain's hands, and she never lets go.
    swap = [gone("held_rope"), put("held_irons", where[2], LAST[1], W), snd("kimpact_impactmetal_light_004_20"), snd("lock_lockeddoorhandlejiggle_20", .12)]
    return [pose("magistrate", "order"), shot(6.05, 5.2, 6., 13, 0, .85, 1.), pose("guard_two", "fasten", .75, marks={3: swap}, otherwise=swap),
            go("guard_two", (5.9, 4.95), (7.6, 5.05), face=W, speed=1.35, delay=1.9), go("magistrate", (4.6, 4.7), (3.6, 6.3), *out, face=W, speed=.9, delay=1.5), shot(4.0, 5.0, 12., 18, 5, .95, 4.6, (0, -.3), 3.),
            go("held_irons", (3.6, 6.4), *out, face=W, speed=.8, delay=3.6), go("guard_two", (6.4, 5.85), (3.6, 6.4), *out, face=W, speed=.8, delay=4.8), beat(8.4)]


# How The Guard holds the Player in hold_player_irons, the row held_irons of story_cast.tres:
#   "off"      the old crouched hold in lines 9 and 10
#   "guard"    the new hold in its place there, and nothing else changes: The Guard strikes the Father down
#   "captain"  that, and she holds the Player through the killing too, so the Captain strikes the Father down
# Then run "stage.py c2_tavern". "stage.py c2_tavern --irons guard FILE" writes a version to another file and leaves the game alone.
IRONS_HOLD = "guard"
HOLD_ROW, HOLD_ART = "held_irons", "hold_player_irons"
# Her hands closing on his arm and letting go. Both start or end with the two standing alone, and with `hold` 1 on the other side. The two breathe as
# they stand, so their standing clips are started where they are on picture 1 at the join (`start`; pictures 1 to 3 are the same for the Guard, 1 and 2 for the Player).
TAKE, RELEASE = "take", "release"


def irons_places(mark):
    """The picture's middle is .08 m behind the Player and the Guard stands .28 m behind that, at the same depth: where the first picture of `take`
    and the last of `release` have them."""
    return (round(mark[0] - .08, 2), mark[1]), (round(mark[0] - .36, 2), mark[1])


def irons_held(mark, t=None, seen=None):
    """The hold from t on. With `take` drawn and `seen` given, her hands close in view at that time instead."""
    show = lambda t: both(HOLD_ROW, "guard", "player_chained", *irons_places(mark)[0], E, None, t)
    if seen is not None and frames(HOLD_ART, TAKE): return [show(seen), pose(HOLD_ROW, TAKE, seen, marks={-1: [pose(HOLD_ROW, "hold")]})]
    return [show(t), pose(HOLD_ROW, "hold", t)]


def irons_outburst(lines, mark):
    """Lines 9 and 10 with the new hold."""
    behind_him = irons_places(mark)[1]
    let_go = length(HOLD_ART, RELEASE)
    lines[9] = [piece("CupFather"), piece("CupMagistrate", show=False), pose("magistrate", "cup"), shot(2.4, 3.75, 5.6, 14, -4, .7), shot(2.4, 3.75, 5.3, 14, -4, .7, 2., delay=.05), pose("player_chained", "stand_side", start=6), emote("player_chained", "Alarm", .3), go("guard", behind_him, face=E, speed=1.1, delay=.3),
        face("magistrate", W, 1.), face("father", W, 1.), shot(7.0, 3.65, 4.7, 13, -2, .8, delay=1.75), *irons_held(mark, 1.8, seen=.95), both("hold_mother", "mother", "cleric", 7.46, 3.7, W, 1.85, 1.9), pose("hold_mother", "hold", 2.7), emote("mother", "Alarm", 2.),
        shot(2.4, 3.75, 5.2, 14, -4, .7, delay=3.7), pose(HOLD_ROW, "strain", 3.75, marks={-1: [pose(HOLD_ROW, "struggle" if frames(HOLD_ART, "struggle") else "hold")]}), beat(3.9)]
    lines[10] = [face("magistrate", W), *([both(HOLD_ROW, "guard", "player_chained", *irons_places(mark)[0], E, let_go), pose(HOLD_ROW, RELEASE, stays=True),
        pose("guard", "stand_sheathed", round(let_go - .04, 2), start=1), pose("player_chained", "stand_side", round(let_go - .04, 2), start=1)] if let_go else []),
        go("guard", (1.5, 4.45), face=E, speed=.8, keep=True, delay=round(let_go + .4, 2)), shot(4.35, 3.2, 6.9, 16, 2, .85), face("father", "magistrate", 6.), beat(1.)]


def irons_killing(lines, X, mark):
    """The "captain" version of line 17 and of the end."""
    ROW, ART, behind_him, let_go = HOLD_ROW, HOLD_ART, irons_places(mark)[1], length(HOLD_ART, RELEASE)
    pull = lambda clip, t: pose(ROW, clip, t, marks={-1: [pose(ROW, "hold")]})
    # The Guard steps up behind the Player, and the Captain goes round behind the Father.
    lines[17] = [c for c in lines[17] if not (c.kind == "WalkCue" and c.fields["Actor"] in ("guard", "guard_two"))]
    lines[17][-1:-1] = [go("guard", (1.55, 3.95), behind_him, face=E, speed=.8, delay=1.5), go("guard_two", (2.6, 1.9), (3.6, 3.1), (5.0, 3.85), (5.36, 4.67), face=W, speed=1.3, delay=1.2), *([pose("player_chained", "stand_side", start=6)] + irons_held(mark, seen=3.) if frames(ART, TAKE) else [])]
    strain = .6
    look = round(max(.1 + length("father", "kneel", .8), strain + length(ART, "strain")), 2)
    turn = round(look + length("father", "kneel_look") - .3, 2)
    blade = round(turn + 2.05, 2)
    # The Captain has no clip for drawing: his sheathing backward, then the first two pictures of his blow.
    draw = [("sheathe", 6, 0.), ("sheathe", 5, .13), ("sheathe", 4, .3), ("sheathe", 2, .42), ("sheathe", 1, .52), ("attack", 0, .66), ("attack", 1, .82)]
    strike = round(blade + 1.12, 2)
    seen, drop = strike + 2.4, 1.5
    end = [shot(3.6, 4.2, 6.2, 14, 0, .74), shot(3.7, 4.25, 5.9, 14, 0, .74, 3., delay=.05), *irons_held(mark), pose("father", "kneel", .1, stays=True), pull("strain", strain), pose("father", "kneel_look", look, stays=True),
        face("magistrate", E, round(turn - .5, 2)), shot(4.1, 5.0, 3.9, 11, -4, .8, delay=turn, blur=5.2), pose("magistrate", "order", round(turn + .3, 2), marks={-1: [pose("magistrate", "stand_back", stays=True)]}),
        both("hold_mother", "mother", "cleric", 7.01, 3.55, W, None, round(strike + .2, 2)), pose("hold_mother", "hold", round(strike + 1., 2)),
        shot(4.05, 4.25, 6.3, 14, 0, .74, delay=round(blade - .1, 2)), pull("strain_weak", round(blade - .05, 2)), *[pose("guard_two", clip, round(blade + t, 2), start=n, still=True) for clip, n, t in draw]]
    # The hold lasts through the black. Then the Guard lets go, and his knees give from the bent legs of the hold.
    behind = [gone("father"), put("father_dead", 4.42, 4.74, W), lie("father_dead", "Out"), pose("guard_two", "sheathe", still=True), pose("guard_two", "sheathe", 2.6),
        *([pose(ROW, RELEASE, round(drop - let_go, 2), stays=True)] if let_go else []), gone(ROW, drop), put("guard", *behind_him, E, drop), pose("guard", "stand_sheathed", drop, start=1), put("player_chained", *mark, E, drop), pose("player_chained", "collapse", drop, start=0 if let_go else 1, stays=True), pose("guard", "look_down", 3.2, stays=True),
        pose("hold_mother", "mother_falls", 2.1, stays=True, marks={-1: [pose("hold_mother", "mother_sobs")]}), shot(4.4, 4.6, 8.4, 21, 0, .45, shift=(0, .1))]
    cut = Cue("BlackCutCue", Cut=Raw('ExtResource("stage_cut")'), Behind=behind, Delay=strike, Wait=True)
    leave = [piece("BackDoor", turn=(0, -100, 0), seconds=.9, delay=round(seen + 8., 2)), go("magistrate", (1.3, 5.05), (.35, 4.95), (-.7, 4.95), speed=.86, delay=round(seen + 5.7, 2)),
        go("guard", (1.5, 4.45), face=E, speed=.8, keep=True, delay=round(seen + 4.6, 2)), go("guard_two", (5.1, 3.95), (3.4, 3.2), (2.3, 3.1), (1.7, 3.35), (1.8, 3.7), face=E, speed=1.35, delay=round(seen + 3.8, 2)), both("help_up", "guard_two", "player_chained", 2.06, 3.7, E, None, round(seen + 7.7, 2))]
    return "tavern_room", lines, [*end, cut, shot(4.2, 4.65, 7.7, 21, 0, .45, 7., (0, .1), round(seen + .4, 2)), *leave, beat(round(seen + 9.9, 2))], 2.


def tavern(irons=None):
    """Everything in metres. The room is 10 x 8, the street door at x 1.0 to 2.4 in the north, the bar from x 4.7 to 8.9 and z 2.0 to
    2.6, the back room's door in the west wall at z 4.6 to 5.3. X = (4.6, 4.7) under the lamp is the Father's mark. A guard strikes him
    down, on the Magistrate's order: the falchion soldier, who was shouted down for reaching for the blade in l04.
    Nobody jumps: everyone is put down once, before the picture shows them, and walks from then on. continuity.py checks it."""
    X = (4.6, 4.7)
    PLAYER = (2.3, 3.7)
    # Where each guest sits, on a stool a little behind that spot, with the cup and the way out past the furniture. Each starts to drink
    # at another picture. They get up and go one after another; the walls hide them once they are in the street.
    west = [(.6, 4.6), (.6, 1.4), (1.35, .75), (1.4, -.6), (.2, -1.1)]
    east = [(6.4, 3.78), (3.85, 3.35), (3.6, 1.9), (2.7, 1.3), (1.9, .75), (1.9, -.6), (3.3, -1.1)]
    crowd = {"patron_one": ((2.43, 6.95), W, "CupOne", [(2.45, 6.4), (2.5, 5.6), (1.5, 5.2)] + west, .7, 3),
             "patron_two": ((7.03, 4.8), E, "CupTwo", [(6.7, 4.4)] + east, .1, 0),
             "patron_three": ((8.77, 4.85), W, "CupThree", [(8.92, 4.45), (8.9, 3.78)] + east, .3, 6)}
    HURRY = {"patron_one": 1.2, "patron_two": 1.26, "patron_three": 1.5}     # a little over each walk's own pace
    seats, frozen, out, away = [], [], [], 0.
    for who, (seat, way, cup, path, late, first) in crowd.items():
        seats += [put(who, *seat, way), pose(who, "sit_drink", start=first)]
        frozen += [pose(who, "sit_drink", 1.75, still=True)]
        rise = length("townsfolk_" + str(len(seats) // 2), "stand_up")
        points = [seat] + path
        long = sum(((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2) ** .5 for p, q in zip(points, points[1:]))
        out += [pose(who, "stand_up", late, marks={1: [piece(cup)]}), go(who, *path, speed=HURRY[who], delay=round(late + rise + .05, 2))]
        away = max(away, late + rise + long / HURRY[who])
    # The drinks. Both stand before the bar, 0.96 m apart, and the camera looks straight at it. People are flat pictures turned to the
    # camera, so in this view they stand in line with the bar's edge and no arm or waist can sink into it. From the side they do.
    # The cups are on the bar behind them, where their hands reach in the picture. A cup is on the bar or in a hand: the loose one goes
    # on the picture that has it in the hand and is back on the picture that lets it go. Nothing on the bar slides.
    # The Magistrate leaves away from the Father, out at the left of the picture and round behind the camera, so he never crosses his face.
    # He waits at the near end of the room, outside every picture of the farewells, until he comes to the lamp in line 17.
    OUT = [(4.3, 3.35), (4.2, 4.6), (4.6, 6.1), (6.4, 6.1)]
    BAR, FRONT, GUEST = (6.35, 1.92), (6.35, 2.74), (5.39, 2.74)       # BAR is behind it, where the Father drinks alone
    along = lambda near, far, seconds, t=None: [shot(5.87, 2.74, far, 8, 0, .95, delay=t), shot(5.87, 2.74, near, 8, 0, .95, seconds, delay=(t or 0) + .05)]
    def up(who, cup, t, then="cup"):
        if frames(who, "cup_up"): return pose(who, "cup_up", t, marks={3: [piece(cup, show=False)], -1: [pose(who, then)]})
        return pose(who, "cup", t, [piece(cup, show=False)])
    def down(who, cup, t=None):
        if frames(who, "cup_down"): return [pose(who, "cup_down", t, marks={5: [piece(cup)]})]
        return [pose(who, "stand", t), piece(cup, delay=t)]
    def pour(t, cups=2):
        if cups == 1: return pose("father", "pour", t, marks={3: [piece("Bottle", show=False)], 16: [piece("Bottle")]})
        if frames("father", "pour_two") == 26: return pose("father", "pour_two", t, marks={3: [piece("Bottle", show=False)], 23: [piece("Bottle")]})
        return pose("father", "pour_two", t, [piece("Bottle", show=False)], marks={-1: [piece("Bottle")]})
    poured, lift = length("father", "pour_two"), length("father", "cup_up", .3)
    CLINK = 4 if frames("father", "toast") == 12 else 2       # the picture of toast on which the cups touch
    # A short rest after the toast and one after the drink. The Magistrate drinks a breath later and keeps his cup in his hand until line 11.
    REST, HELD = .4, .4
    toast = lambda t: [pose(who, "toast", t, marks={**({CLINK: [clink(None)]} if who == "father" else {}), -1: [pose(who, "cup"), pose(who, "drink", REST + late, marks={-1: [pose(who, "cup"), *(down(who, "CupFather", HELD) if who == "father" else [])]})]})
        for who, late in (("father", 0), ("magistrate", .18))]
    toasted = REST + HELD + length("father", "toast") + max(length("father", "drink"), length("magistrate", "drink") + .18)
    kiss, hug = length("kiss", "play"), length("hug_cleric", "play")
    lines = {
        # The room at rest, the doors, the irons. The four stand in the street behind the shut doors from the start.
        # The Player stops short on the doorstep at the sight of the Father, and nobody touches him.
        1: [put("father", 6.3, 1.15, W), pose("father", "wipe"), *seats, put("mother", 7.0, 3.2, E), put("cleric", 7.42, 3.2, W),
            put("magistrate", 1.7, -.35, S), put("player_chained", 1.7, -1.05, E), put("guard", 1.1, -1.2, E), put("guard_two", 2.3, -1.8, S),
            shot(4.9, 3.4, 12.2, 21, 0, .8), shot(2.9, 2.6, 8.8, 17, -4, .85, 2.6, delay=1.3),
            piece("DoorWest", turn=(0, -104, 0), seconds=.28, delay=1.6), piece("DoorEast", turn=(0, 104, 0), seconds=.32, delay=1.6), Cue("QuakeCue", Delay=1.75),
            piece("Lamp3", swing=11., seconds=16., delay=1.75), piece("CupTable", (.1, .05, 0), (0, 20, -92), .35, 1.8),
            go("magistrate", (1.7, .4), (2.75, 2.65), face=E, speed=.86, delay=1.95), go("player_chained", (1.7, -.05), face=E, speed=.8, delay=2.1), go("guard", (1.12, -.1), face=E, delay=2.2),
            *frozen, emote("patron_two", "Exclaim", 2.2), emote("patron_three", "Exclaim", 2.4), face("mother", W, 1.95),
            go("player_chained", PLAYER, face=E, speed=.68, delay=4.4),
            go("guard", (1.35, .3), (1.25, 1.4), (1.6, 4.05), face=E, delay=5.), go("guard_two", (1.9, -.5), (1.9, .3), (2.6, .95), (3.35, .75), face=W, delay=5.4),
            shot(5.6, 2.0, 6.1, 15, 4, .85, delay=6.3), shot(5.6, 2.0, 5.7, 15, 4, .85, 3.6, delay=6.35), pose("father", "stand", 6.7), emote("mother", "Alarm", 6.4), emote("father", "Ellipsis", 7.), beat(7.9)],
        2: [*out, shot(4.6, 3.9, 10.4, 20, 0, .75), shot(4.4, 3.9, 9.8, 19, 0, .75, 4., delay=.05), beat(3.4),
            shot(3.0, 3.4, 6.4, 15, 5, .8, delay=round(away - 1., 2)), shot(2.9, 3.4, 6., 15, 5, .8, 4., delay=round(away - .95, 2))],
        3: [go("guard_two", (2.5, 1.05), (1.75, 1.05), face=E), face("mother", "father"), go("father", BAR, face=W), up("father", "CupFather", 1.), *down("father", "CupFather", round(1. + lift + .7, 2)), shot(6.2, 2.1, 6.1, 10, 4, .85), shot(6.2, 2.0, 5.4, 10, 4, .9, 5., delay=.05), face("mother", W, 3.)],
        4: [piece("DoorWest", seconds=.8, delay=.5), piece("DoorEast", seconds=.8, delay=.6), piece("CupFather"), go("father", (4.1, 1.35), (4.0, 2.15), face=W, speed=1.1), go("guard", (2.35, 4.25), (3.25, 3.5), (3.4, 2.75), face=E, speed=1.3, delay=1.2), emote("guard", "Exclaim", 3.1), beat(3.5),
            shot(3.6, 2.9, 7.4, 16, 0, .8), shot(3.5, 2.9, 6.3, 16, 0, .8, 9., delay=.05), face("guard_two", E, 4.4)],
        5: [*map(gone, crowd), go("magistrate", (2.93, 2.7), face=E), face("guard", "magistrate", .3), emote("magistrate", "Anger", .3), face("father", E, 1.6), shot(3.3, 2.9, 5.5, 14, 5, .8), shot(3.3, 2.9, 5., 14, 5, .8, 8., delay=.05)],
        6: [go("guard_two", (2.6, .95), (3.42, .65), face=W, delay=.2), go("guard", (3.25, 3.5), (2.35, 4.3), (1.6, 4.05), face=E, speed=1.2), pose("magistrate", "order", .9), face("father", "magistrate"), pose("player_chained", "lift_head", 2.6), beat(2.2), shot(3.3, 2.9, 6.4, 15, 0, .8), shot(3.5, 2.9, 5.7, 15, 0, .8, 9., delay=.05)],
        # The first round. The Father comes round the end of the bar, and the women step back as the Magistrate follows him.
        7: [go("guard_two", (4.25, .6), face=W, delay=.6), go("father", (4.05, 3.1), (5.8, 3.2), FRONT, face=W, speed=1.2), go("magistrate", (3.8, 3.35), (4.9, 3.25), GUEST, face=E, speed=.9, delay=.7), shot(5.2, 2.6, 6.4, 17, 4, .85), shot(5.4, 2.6, 6., 17, 4, .85, 3., delay=.05),
            go("mother", (7.25, 3.7), face=W, delay=.2), go("cleric", (7.83, 3.7), face=W), *along(3.1, 3.4, 5., 3.2), pour(3.4), beat(round(3.4 + poured + .15, 2))],
        8: [up("father", "CupFather", .1), up("magistrate", "CupMagistrate", .3), *toast(round(.3 + lift + .2, 2)), beat(round(.6 + lift + toasted, 2))],
        9: [piece("CupFather"), piece("CupMagistrate", show=False), pose("magistrate", "cup"), shot(2.4, 3.75, 5.6, 14, -4, .7), shot(2.4, 3.75, 5.3, 14, -4, .7, 2., delay=.05), go("guard", (1.94, 3.72), face=E, speed=1.3), emote("player_chained", "Alarm", .3), both("hold_player", "guard", "player_chained", 2.22, 3.71, E, None, .5), pose("hold_player", "hold", .5 + length("hold_player", "play", 1.)),
            face("magistrate", W, 1.), face("father", W, 1.), shot(7.0, 3.65, 4.7, 13, -2, .8, delay=1.75), both("hold_mother", "mother", "cleric", 7.46, 3.7, W, 1.85, 1.9), pose("hold_mother", "hold", 2.7), emote("mother", "Alarm", 2.),
            shot(2.4, 3.75, 5.2, 14, -4, .7, delay=3.7), beat(3.9)],
        # The Guard steps back from the Player, clear of the picture for the rest of the scene. The Magistrate speaks to the Player from
        # the bar, with the cup in his hand.
        10: [face("magistrate", W), both("hold_player", "guard", "player_chained", 2.22, 3.71, E, .6), pose("hold_player", "release"), go("guard", (1.5, 4.45), face=E, speed=.8, keep=True, delay=.75), shot(4.35, 3.2, 6.9, 16, 2, .85), face("father", "magistrate", 6.), beat(1.)],
        # The last round: no toast. The Father fills his own cup and drinks, and the Magistrate's hand trembles. As he says that it is time
        # he sets his cup down, once the Father's hand is off the bar, and goes.
        11: (lambda p: (lambda d: (lambda t: [*along(2.8, 3.2, 8.), piece("Fire", seconds=5., energy=4.4), piece("FirePeople", seconds=5., energy=1.5), face("magistrate", E), face("father", W), pour(.5, cups=1), up("father", "CupFather", round(p + .2, 2)), pose("magistrate", "cup_tremble", round(d - .3, 2)),
             pose("father", "drink", d, marks={-1: [pose("father", "cup"), *down("father", "CupFather", .2)]}), *down("magistrate", "CupMagistrate", round(t + 1., 2)), go("magistrate", *OUT, face=W, speed=1.2, delay=round(t + 1. + length("magistrate", "cup_down", .9) + .3, 2)), beat(t)])
             (round(d + length("father", "drink") + .1, 2)))(round(p + .2 + lift + .3, 2)))(.5 + length("father", "pour")),
        # Farewells, at the end of the bar. He goes there, she comes to meet him, and the Cleric after her.
        # The picture stays on the Father until he moves, or a quick click would show the Magistrate still on his way round the camera.
        12: [pose("father", "stand"), piece("CupFather"), pose("magistrate", "stand"), piece("CupMagistrate"), piece("Bottle"), go("guard_two", (2.6, 1.), (1.3, .95), face=E), go("father", (5.9, 3.2), (4.05, 3.3), face=E, delay=.5), go("mother", (4.44, 3.3), face=W, speed=1.1, delay=.9), go("cleric", (5.55, 3.75), face=W, delay=1.6),
             shot(4.6, 2.9, 6.4, 15, 0, .8, delay=1.5), shot(4.5, 3.2, 4.9, 14, 0, .78, 2.4, delay=1.55), both("kiss", "father", "mother", 4.25, 3.3, E, kiss, 3.55), pose("cleric", "bow_head", 3.9, stays=True)]
             + (lambda k: [go("mother", (5.5, 3.0), face=W, delay=k + .1), go("father", (4.15, 3.85), face=E, delay=k + .1), go("cleric", (4.79, 3.85), face=W, delay=k + .1), both("hug_cleric", "father", "cleric", 4.46, 3.85, E, hug, k + 1.1),
                 *(lambda h: [go("father", (3.25, 3.72), face=W, delay=h), shot(2.9, 3.75, 5.6, 15, 0, .72, delay=h + .1), shot(2.8, 3.75, 5.2, 15, 0, .72, 4., delay=h + .15), pose("guard", "look_down", h + 1.9), beat(round(h + 1.2, 2))])(round(k + 1.1 + hug + .1, 2))])(round(3.55 + kiss, 2)),
        13: [go("father", (3.1, 3.72), face=W, delay=.3), shot(2.75, 3.72, 4.6, 14, 4, .72, 9.), go("cleric", (5.6, 3.95), (7.38, 3.55), face=W, delay=.3), go("mother", (6.8, 3.55), face=W, delay=2.)],
        14: [go("father", (2.74, 3.7), face=W), pose("father", "nod", 1.2), face("guard_two", E, 1.), shot(2.55, 3.72, 4.2, 13, 3, .74), shot(2.55, 3.72, 3.8, 13, 3, .74, 7., delay=.05), beat(.8)],
        15: [both("hug_player", "father", "player_chained", 2.64, 3.7, W), beat(1.8), shot(2.5, 3.72, 3.5, 12, -2, .76, 9.)],
        16: [go("father", (3.25, 3.7), face=W, keep=True), shot(2.65, 3.7, 5., 14, 3, .72), shot(2.65, 3.7, 4.5, 14, 3, .72, 9., delay=.05), face("guard", E, .8), beat(1.)],
        # He takes his place under the lamp. The Magistrate comes over, whispers, and walks away behind his back toward the far door.
        # The Captain takes over the Player and the Guard goes round behind the Father.
        17: [go("father", X, face=W), go("magistrate", (5.17, 4.72), face=W, speed=1., delay=1.25), shot(4.2, 4.3, 6.6, 15, 3, .75), shot(4.4, 4.5, 5.8, 15, 3, .75, 6., delay=.05), emote("magistrate", "Ellipsis", 3.1), pose("father", "nod", 4.), pose("mother", "hand_to_mouth", 4.4, stays=True),
             go("magistrate", (4.95, 5.4), (3.2, 5.3), face=W, speed=.95, delay=4.3), go("guard_two", (2.4, 2.2), (1.75, 3.1), (1.7, 3.5), face=E, delay=1.5), go("guard", (2.2, 4.4), (3.5, 3.75), (5.0, 3.85), (5.36, 4.67), face=W, speed=1.15, delay=1.6), beat(6.2)],
    }
    irons = irons or IRONS_HOLD
    assert irons in ("off", "guard", "captain"), irons
    if irons != "off": irons_outburst(lines, PLAYER)
    if irons == "captain": return irons_killing(lines, X, PLAYER)
    # The kneeling, the order, the blade. The black comes on the last picture of draw_raise, as the arm starts down. The Magistrate's hand
    # drops 0.67 s into `order`, and the picture cuts to the Guard on it.
    raised = length("garrison_falchion", "draw_raise", .8)
    # Before that the Father looks up at the Player and nods.
    look = round(.1 + length("father", "kneel", .8), 2)
    turn = round(look + length("father", "kneel_look") - .3, 2)     # the picture goes to the Magistrate
    blade = round(turn + 2.05, 2)       # he has given the sign and turned his back
    strike = round(blade + raised, 2)
    # The Mother starts forward as the blade comes out, and the Cleric holds her. They stay so through the black.
    end = [pose("father", "kneel", .1, stays=True), pose("father", "kneel_look", look, stays=True), both("hold_mother", "mother", "cleric", 7.01, 3.55, W, None, round(blade + .15, 2)), pose("hold_mother", "hold", round(blade + .95, 2)),
           face("magistrate", E, round(turn - .5, 2)), shot(4.1, 5.0, 3.9, 11, -4, .8, delay=turn, blur=5.2),
           pose("magistrate", "order", round(turn + .3, 2), marks={-1: [pose("magistrate", "stand_back", stays=True)]}),
           shot(4.95, 4.7, 4.4, 13, 0, .72, delay=round(blade - .1, 2)), pose("guard", "draw_raise", blade, stays=True, otherwise=[pose("guard", "attack", .4)])]
    # Only the Father and the blade have moved in the black.
    behind = [gone("father"), put("father_dead", 4.42, 4.74, W), lie("father_dead", "Out"), pose("guard", "wipe_sheathe", still=True), pose("player_chained", "collapse", 1.5, stays=True), pose("hold_mother", "mother_falls", 2.1, stays=True, marks={-1: [pose("hold_mother", "mother_sobs")]}), pose("guard", "wipe_sheathe", 3.2, stays=True, marks={-1: [pose("guard", "look_down", stays=True)]}),
              shot(4.4, 4.6, 8.4, 21, 0, .45, shift=(0, .1))]
    cut = Cue("BlackCutCue", Cut=Raw('ExtResource("stage_cut")'), Behind=behind, Delay=strike, Wait=True)
    seen = strike + 2.4     # the picture starts to come back
    # A second of nothing. Then the Player's knees go, the Mother falls, and the Guard wipes the blade. The Magistrate leaves by the back
    # room's door, and the Captain helps the Player up.
    leave = [piece("BackDoor", turn=(0, -100, 0), seconds=.9, delay=round(seen + 8., 2)), go("magistrate", (1.3, 5.05), (.35, 4.95), (-.7, 4.95), speed=.86, delay=round(seen + 5.7, 2)), go("guard_two", (1.8, 3.7), face=E, delay=round(seen + 6.9, 2)), both("help_up", "guard_two", "player_chained", 2.06, 3.7, E, None, round(seen + 7.7, 2))]
    return "tavern_room", lines, [*end, cut, shot(4.2, 4.65, 7.7, 21, 0, .45, 7., (0, .1), round(seen + .4, 2)), *leave, beat(round(seen + 9.9, 2))], 2.


def after():
    # The Magistrate stands at the table's end with the light behind him, the Player before him, the Cleric and the Mother by the door.
    # Nobody crosses while they talk. He leaves behind the Player, and the Mother has gone to the Player by then, so the way is clear.
    lines = {
        1: [put("magistrate", 4.05, 2.45, W), shot(3.4, 2.8, 9.2, 18, 0, .8), put("player_chained", 1.76, 2.5, E), go("player_chained", (2.95, 2.75), face=E, delay=.4),
            put("cleric", 2.4, -.8, W), go("cleric", (1.35, -.5), (1.35, 1.2), (1.05, 2.75), face=E, delay=.1), put("mother", 2.4, -.8, W, 2.1), go("mother", (1.35, -.5), (1.4, 1.0), (1.95, 1.95), face=E, delay=2.2),
            shot(3.0, 3.0, 6.4, 15, 4, .75, 3., delay=2.8), pose("magistrate", "tremble", 6.4), pose("magistrate", "stand", 8.4), pose("mother", "hand_to_mouth", 8.8, stays=True), beat(5.8)],
        # He turns to the table before the question comes, and has his back to the Player when it does. Facing west flips his pictures, so
        # `look_back` looks at the Player on the left, and the case stays in the same hand as in his flipped front view.
        2: [pose("magistrate", "stand_back", .2), pose("player_chained", "lift_head", 1.4), pose("magistrate", "look_back", 2.7, marks={-1: [pose("magistrate", "stand_back")]}), go("player_chained", (3.2, 2.72), face=E, delay=.6), beat(1.3), shot(3.4, 2.5, 5.2, 14, -4, .8), shot(3.4, 2.5, 4.8, 14, -4, .8, 4., delay=.05)],
        3: [pose("magistrate", "stand", .5), face("magistrate", W, .5), go("mother", (2.55, 2.5), face=E, delay=.9), go("cleric", (1.35, 2.95), face=E, delay=1.6), beat(1.2), shot(3.0, 2.6, 6., 15, 3, .78), shot(3.0, 2.6, 5.6, 15, 3, .78, 5., delay=.05)],
    }
    # He stops in the door and looks back once. She has her hand to the Player before he is gone.
    end = [go("magistrate", (3.7, 1.75), (2.4, 1.4), (1.4, .75), face=S, speed=.8, delay=.2), face("player_chained", W, 1.8), face("cleric", N, 2.4), face("mother", W, 1.5), go("mother", (2.6, 2.71), face=E, delay=6.6), both("mother_player", "mother", "player_chained", 2.96, 2.72, E, None, 7.1), pose("mother_player", "hold", 7.1 + length("mother_player", "play", 2.)),
           shot(2.6, 2.6, 7., 16, 0, .7, 4., delay=.3), go("magistrate", (1.35, -.5), (2.4, -.8), speed=.8, delay=5.6), gone("magistrate", 8.2),
           face("cleric", E, 7.4), go("cleric", (1.95, 2.95), face=E, delay=7.4), shot(2.7, 2.7, 5.2, 15, 0, .72, 4.6, delay=6.2), beat(13.5)]
    return "back_room", lines, end, 1.6


def cell():
    # One way in, the gate in the bars. Light comes along the passage, the Stranger with it. The gate swings into the cell, he steps
    # through, and it falls shut behind him, so that he stands against the lit bars.
    lines = {
        1: [at("friend_captive", (1, 1), E, (.2, .1)), lie("friend_captive", "Awake"), shot(2.5, 1.5, 7.4, 16, 0, .85), shot(2.9, 1.5, 7.8, 16, -6, .85, 3.4, delay=1.4),
            piece("GateLight", seconds=1.2, delay=1.2, energy=6.), piece("FriendLight", seconds=1.2, delay=1.2, energy=3.), emote("friend_captive", "Alarm", 1.6), pose("friend_captive", "rise", 1.6, marks={1: [pose("friend_captive", "sit_up", marks={-1: [pose("friend_captive", "cover_eyes")]})]}),
            at("stranger", (6, -2), W, (0, .5), 1.7), walk("stranger", (4, -2), face=W, stop=(-.35, .5), delay=1.75), piece("Gate", turn=(0, 96, 0), seconds=.9, delay=3.2), piece("FriendLight", seconds=.8, delay=3.25, energy=6.),
            pose("friend_captive", "get_up", 4.1, marks={-1: [pose("friend_captive", "rise", start=3)]}), walk("stranger", (4, 0), stop=(-.4, -.3), delay=3.8), walk("stranger", (3, 1), face=W, stop=(-.1, 0), delay=4.8, wait=True), walk("friend_captive", (1, 0), face=E, delay=round(4.2 + length("friend_captive", "get_up") + length("friend_captive", "rise") * .6, 2), keep=True, stop=(.1, .3), wait=True),
            piece("Gate", seconds=1.1, delay=5.5), piece("FriendLight", seconds=.9, delay=5.6, energy=4.)],
        # The Stranger while he says it, before the lit bars, with the Friend at the edge he looks toward.
        2: [shot(3.15, 1.55, 4., 10, -12.5, .9), shot(3.15, 1.55, 3.8, 10, -12.5, .9, 4., delay=.05)],
        3: [pose("friend_captive", "sink_down", .35, marks={-1: [pose("friend_captive", "grief")]}), beat(1.7), shot(2.15, 1.5, 4.8, 15, -4, .62, delay=.1), shot(2.1, 1.5, 4.5, 15, -4, .62, 4., delay=.15)],
        # From the left, so that his hand comes out against the lit bars.
        4: [pose("friend_captive", "grief"), shot(2.35, 1.6, 3.95, 7, -28, .72), shot(2.35, 1.6, 3.8, 7, -28, .72, 9., delay=.05), walk("stranger", (2, 1), face=W, delay=.1, stop=(.3, .3)),
            pose("stranger", "offer", .75, marks={6: [pose("stranger", "offer", start=6, still=True)]})],
    }
    # The hand is still out, and the Friend looks up at it.
    return "cell_room", lines, [pose("stranger", "offer", .1, start=6, still=True), pose("friend_captive", "look_up", .6, stays=True),
        beat(3.8)], 2.6


# Where the small cinema box stands (TextPlacement.cs): the spot and the widest it grows, for a scene and for single lines.
PORTRAITS = {"c1_court", "c2_tavern", "c2_after", "c3_cell"}   # scenes whose box shows the speaker's face, on every line
SPOTS = ["NormalBox", "TopLeft", "Top", "TopRight", "Left", "Right", "BottomLeft", "Bottom", "BottomRight", "Free"]
PLACES = {
    "c1_court": {0: ("Bottom", .62)},
    "c2_tavern": {0: ("Bottom", .62)},
    "c2_after": {0: ("Bottom", .62), 3: ("BottomLeft", .5)},
    "c3_cell": {0: ("Bottom", .62)},
}


def write(file, scene, lines, end, fade, to=None):
    path = ROOT / f"assets/story/{file}.tres"
    text = path.read_text(encoding="utf8")
    text = re.sub(r'\[ext_resource [^\n]*id="stage_\w+"\]\n', "", text)
    text = re.sub(r'\[sub_resource type="Resource" id="(?:cue|place)_\w+"\]\n.*?\n\n', "", text, flags=re.S)
    text = re.sub(r'^(StageCues|EndCues|EndFadeSeconds|Backdrop|CutsceneSet|TextPlace) = .*\n', "", text, flags=re.M)
    bare = text
    kinds = {}

    def build(cues, prefix):
        out, ids = "", []
        for n, cue in enumerate(cues, 1):
            fields = ""
            for key, x in cue.fields.items():
                if isinstance(x, list):
                    inner, inner_ids = build(x, f"{prefix}_{n:02d}{key[0].lower()}")
                    out += inner
                    fields += f"{key} = Array[ExtResource(\"stage_StageCue\")]([{', '.join(inner_ids)}])\n"
                else: fields += f"{key} = {x if isinstance(x, Raw) else val(x)}\n"
            kinds[cue.kind] = True
            i = f"cue_{prefix}_{n:02d}"
            out += f'[sub_resource type="Resource" id="{i}"]\nscript = ExtResource("stage_{cue.kind}")\n{fields}\n'
            ids.append(f'SubResource("{i}")')
        return out, ids

    places = ""
    for n, (spot, wide) in PLACES[file].items():
        kinds["TextPlacement"] = True
        places += f'[sub_resource type="Resource" id="place_{n}"]\nscript = ExtResource("stage_TextPlacement")\nSpot = {SPOTS.index(spot)}\nMaxWidth = {wide:g}\n' + ("ShowPortrait = true\n" if file in PORTRAITS else "") + "\n"
    first = text.index('[sub_resource type="Resource" id="l01"]')
    text = text[:first] + places + text[first:]
    for n, cues in lines.items():
        block, ids = build(cues, f"l{n:02d}")
        head = f'[sub_resource type="Resource" id="l{n:02d}"]\nscript = ExtResource("2_line")\n'
        assert text.count(head) == 1, (file, n)
        text = text.replace(head, block + head + f'StageCues = Array[ExtResource("stage_StageCue")]([{", ".join(ids)}])\n' + (f'TextPlace = SubResource("place_{n}")\n' if n in PLACES[file] else ""))
    block, ids = build(end, "end")
    foot = '[resource]\nscript = ExtResource("1_seq")\n'
    assert text.count(foot) == 1
    text = text.replace(foot, block + foot + f'Backdrop = 2\nCutsceneSet = ExtResource("stage_set")\nTextPlace = SubResource("place_0")\nEndCues = Array[ExtResource("stage_StageCue")]([{", ".join(ids)}])\nEndFadeSeconds = {fade:g}\n')
    kinds["StageCue"] = True
    ext = "".join(f'[ext_resource type="Script" path="{SCRIPTS.get(k, CUTSCENE)}{k}.cs" id="stage_{k}"]\n' for k in sorted(kinds))
    ext += f'[ext_resource type="PackedScene" path="res://scenes/story/cutscene/rooms/{scene}.tscn" id="stage_set"]\n'
    if "SoundCue" in kinds: ext += '[ext_resource type="AudioStream" path="res://assets/audio/cup_clink.tres" id="stage_clink"]\n'
    ext += "".join(f'[ext_resource type="AudioStream" path="res://assets/audio/sfx/{s}.ogg" id="stage_snd_{s}"]\n' for s in sorted(set(re.findall(r'"stage_snd_(\w+)"', text))))
    if "BlackCutCue" in kinds: ext += '[ext_resource type="PackedScene" path="res://scenes/story/cutscene/execution_cut.tscn" id="stage_cut"]\n'
    anchor = [m for m in re.finditer(r"\[ext_resource [^\n]*\n", text)][-1].end()
    text = text[:anchor] + ext + text[anchor:]
    spoken = lambda s: re.findall(r'^(?:Speaker|Text|Emotion) = .*', s, flags=re.M)
    assert spoken(bare) == spoken(text)
    (to or path).write_text(text, encoding="utf8", newline="\n")
    print(to or file, len(lines), "lines,", text.count('id="cue_'), "cues")


# Name the files to write: "stage.py c1_court". Without a name it stops, so nobody writes over another room by accident.
FILES = {"c1_court": court, "c2_tavern": tavern, "c2_after": after, "c3_cell": cell}
if sys.argv[1:] == ["c1_court", "--arms"]:     # a try-out beside the game, see court_arms()
    write("c1_court", *court(), to=ROOT / "scenes/dev/court_arms/c1_court_arms.tres")
    sys.exit()
if sys.argv[1:3] == ["c2_tavern", "--irons"]:     # a try-out beside the game, see IRONS_HOLD
    write("c2_tavern", *tavern(irons=sys.argv[3]), to=pathlib.Path(sys.argv[4]))
    sys.exit()
if not sys.argv[1:] or any(name not in FILES for name in sys.argv[1:]): sys.exit("stage.py " + " | ".join(FILES))
for name in sys.argv[1:]: write(name, *FILES[name]())

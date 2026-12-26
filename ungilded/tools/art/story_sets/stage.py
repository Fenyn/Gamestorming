"""First draft of the staging: puts the stage cues into c1_court, c2_tavern, c2_after and c3_cell (.tres).
It changes no line and keeps the comments. Running it again replaces every cue whose id starts with "cue_", so once
the cues have been changed in the editor, change them there and leave this alone.
Run: python tools/art/story_sets/stage.py"""
import pathlib, re, sys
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
    return Cue("WalkCue", Actor=who, Points=Raw("Array[Vector2]([" + ", ".join(f"Vector2({x:g}, {z:g})" for x, z in points) + "])"),
        EndFacing=Raw(i2(face)) if face else None, SecondsPerTile=round(1 / (speed or SPEED.get(who, 1.)), 3), KeepFacing=keep, Wait=wait, Delay=delay)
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


def court():
    """Everything in metres. The room is 13 x 11, the doors in the west wall at z 6.2 to 7.4, the platform north of z 3.9 with its steps at
    x 4.6 to 8.4, the Magistrate's desk on it at x 5.0 to 8.0 and z 2.4 to 3.1. MARK is the captive's place on the carpet.
    Nobody jumps: everyone is put down once, and whoever is sent out waits in the passage behind the doors until called back."""
    MARK, DESK, STEPS, TABLE = (6.5, 6.0), (6.5, 1.95), (6.1, 3.5), (8.98, 5.1)
    SIDE, POST = (5.25, 3.5), (4.1, 4.75)      # the Magistrate at the west end of the steps, and the Guard, both clear of the Captain and the Player
    IRONS = (7.0, 5.2)      # where the Captain stops the Player short of the steps, and puts on the irons
    door = lambda t, opens=True, seconds=.3: [piece("DoorNorth", turn=(0, -90 if opens else 0, 0), seconds=seconds, delay=t), piece("DoorSouth", turn=(0, 90 if opens else 0, 0), seconds=seconds, delay=t), piece("DoorLight", energy=9. if opens else 0., seconds=seconds, delay=t)]
    LAID = dict(move=(.17, 0, .05), turn=(0, -20, 0))      # how the dagger lies once it has been thrown back
    LAY = 3                 # the picture of the Captain's `lay` on which the hand is on the table, .72 m ahead
    END = (4.64, 2.75)      # the west end of the desk, where the fist comes down on it
    out = [(.9, 6.75), (-.6, 6.8)]
    lines = {
        # The room at work and the Magistrate at the window. The doors; the clerk's pen stops; the Magistrate does not turn.
        1: [put("magistrate", 6.5, 1.0, E), pose("magistrate", "stand_back"), put("clerk", 1.8, 5.1, E), pose("clerk", "write"), piece("Quill", show=False), put("post_one", 4.3, 4.55, E), put("post_two", .75, 5.6, E),
            put("guard_two", -.7, 6.8, E), put("player_bound", -1.525, 6.79, E), put("guard", -2.628, 6.79, E),
            shot(6.7, 3.9, 14.6, 19, 0, 1.2), shot(6.2, 4.0, 13.8, 19, 0, 1.2, 2.4, delay=.05),
            shot(1.6, 6.5, 7.2, 13, 40, .8, delay=1.8), *door(2.0), snd("metal_metal_slam_01_20", 2.0), snd("metal_wood_misc_08_12", 2.12), Cue("QuakeCue", Amplitude=.03, Seconds=.35, Dust=False, Delay=2.12), pose("clerk", "stand", 2.2), face("clerk", W, 2.3), emote("clerk", "Exclaim", 2.3),
            go("guard_two", (1.2, 6.75), (3.6, 6.1), (8.2, 5.35), (8.9, 5.0), face=E, delay=2.2),
            go("player_bound", (1.86, 6.79), face=E, speed=1.106, delay=2.3), go("guard", (1.18, 6.79), face=E, speed=1.303, delay=2.2),
            # The one shove, one picture of both with its middle at x 1.4, seen square. It starts on the Guard's first walk picture at x 1.02 and the Player's second at x 1.46, and it ends
            # with them standing at x 1.18 and 1.86. The walks end there behind it. A walk's length sets its picture: .7236 m a round for the Player, .9016 m for the Guard. The hands land after .18 s.
            shot(1.5, 6.6, 5.4, 14, 0, .8, delay=4.1), shot(1.9, 6.6, 4.9, 14, 0, .8, 1.6, delay=4.15),
            both("shove_in", "guard", "player_bound", 1.4, 6.79, E, .9, 5.), snd("kimpact_impactsoft_heavy_001_20", 5.18),
            shot(3.7, 5.8, 8.8, 16, 8, .85, delay=6.05), shot(6.0, 5.5, 9.4, 17, -2, .85, 3.8, delay=6.1),
            go("player_bound", (3.2, 6.35), MARK, face=E, speed=1., delay=5.97), go("guard", (3.2, 6.45), (5.3, 6.35), face=E, speed=1., delay=6.15), beat(9.)],
        2: [shot(6.5, 2.1, 6.2, 13, 4, 1.42, shift=(0, -.15)), shot(6.5, 2.0, 5.6, 13, 4, 1.42, 5., (0, -.15), .05), face("clerk", E), pose("clerk", "write")],
        # Nobody answers. Then the Magistrate whirls round and comes up to the desk.
        3: [shot(6.55, 6.1, 6.2, 14, -8, .72), shot(6.55, 6.1, 5.9, 14, -8, .72, 1.8, delay=.05), go("player_bound", (6.36, 6.02), face=E, keep=True, speed=.6, delay=.6),
            shot(6.5, 2.3, 6.6, 12, 3, 1.4, shift=(0, -.15), delay=1.9), pose("magistrate", "stand", 2.2), face("magistrate", W, 2.2), go("magistrate", (6.45, 1.35), DESK, face=E, speed=1., delay=2.4), snd("kimpact_footstep_wood_001_20", 3.3), emote("magistrate", "Anger", 3.2), beat(3.5)],
        # On "a map", the Captain lays it on the table.
        4: [shot(6.5, 6.1, 6.1, 14, -8, .72), shot(6.5, 6.1, 5.8, 14, -8, .72, 2., delay=.05), shot(9.5, 5.0, 4.8, 24, 4, .55, delay=2.1), pose("guard_two", "lay", 2.2, marks={LAY - 1: [piece("Map", (0, .05, 0), (0, -6, 0), 0.)], LAY: [piece("Map", seconds=.08), snd("krpg_bookflip2_20")]},
            otherwise=[piece("Map", (-.12, .3, 0), (0, -14, 0), 0., .05), piece("Map", seconds=.35, delay=.1), snd("krpg_bookflip2_20", .15)])],
        5: [shot(6.35, 2.4, 5.5, 12, -2, 1.3, shift=(0, -.2)), shot(6.3, 2.4, 5.2, 12, -2, 1.3, 4., (0, -.2), .05), go("magistrate", (6.1, 1.98), face=E, speed=.7, delay=.2), emote("magistrate", "Question", .4), beat(.7)],
        6: [shot(6.55, 6.1, 6., 14, -8, .72), shot(6.6, 6.1, 5.7, 14, -8, .72, 5., delay=.05)],
        # The dagger comes out last. The Magistrate looks at it before the question.
        7: [shot(9.6, 4.9, 4.6, 22, 0, .6), piece("Map"), pose("guard_two", "lay", .5, marks={LAY - 1: [piece("Dagger", (0, .05, 0), (0, 0, 0), 0.)], LAY: [piece("Dagger", seconds=.04), snd("kimpact_impactmetal_light_001_20", .03)]},
                otherwise=[piece("Dagger", (0, .28, 0), (0, 20, 0), 0., .05), piece("Dagger", seconds=.18, delay=.1), snd("kimpact_impactmetal_light_001_20", .24)]),
            face("magistrate", E, .9), shot(6.4, 2.4, 5.6, 11, 6, 1.25, delay=1.7), emote("magistrate", "Ellipsis", 1.9), beat(2.7)],
        # The Guard's face, to be known again in the tavern. Behind them the Magistrate comes round to the end of the desk.
        8: [piece("Dagger"), go("guard", (5.45, 6.2), face=E, delay=.3), go("magistrate", (4.64, 1.98), END, face=E, speed=.9, delay=.2), shot(5.75, 6.2, 4.3, 11, -8, .88), shot(5.9, 6.2, 3.6, 10, -8, .93, 5., delay=.05), beat(.6)],
        9: [face("player_bound", W), emote("player_bound", "Alarm"), go("player_bound", (6.08, 6.12), face=W, speed=1.1, delay=.25), shot(5.55, 6.1, 5.7, 14, 2, .85), beat(.8),
            # A step in and a hand on the hilt are enough: the Player backs off alone.
            go("guard", (5.7, 6.16), face=E, delay=2.4), pose("guard", "draw_raise", 2.75, marks={2: [pose("guard", "draw_raise", start=2, still=True), snd("kimpact_impactmetal_light_000_20")]}), go("player_bound", (6.5, 6.04), face=W, speed=.75, delay=2.95, keep=True)],
        # The desk is struck. Everybody in the room feels it.
        10: [shot(6.3, 4.0, 9.7, 14, 0, .95, shift=(0, -.85)), pose("magistrate", "slam", .15), *(lambda t: [snd("kimpact_impactpunch_heavy_001_20", t), snd("metal_wood_misc_08_12", t), Cue("QuakeCue", Amplitude=.09, Seconds=.55, Dust=False, Delay=t), shot(6.3, 3.9, 9.1, 14, 0, .95, .18, (0, -.8), t),
             piece("DeskCandle", (.03, .09, 0), (0, 0, 9), .07, t), piece("DeskCandle", seconds=.3, delay=t + .1), piece("DeskLight", energy=.5, seconds=.05, delay=t), piece("DeskLight", energy=2.4, seconds=1.3, delay=t + .35),
             piece("Quill", (-.06, .2, 0), (0, 0, 20), 0., t), piece("Quill", (.14, 0, .06), (0, 30, -70), .2, t + .03), pose("clerk", "stand", t), emote("magistrate", "Anger", t + .05), face("player_bound", W, t), pose("player_bound", "flinch", t + .02), beat(t + .12)])(.425)],
        # The shock holds. Then the room empties, all but the Guard, and the Magistrate comes round the desk.
        11: [shot(6.2, 5.5, 8.9, 16, -3, .85, 2.2, delay=.5), beat(1.6), go("magistrate", (4.75, 3.4), STEPS, face=S, speed=.9, delay=1.7),
            *door(2.6, seconds=.7), go("clerk", (1.32, 5.25), (1.4, 6.0), *out, (-2.6, 6.4), speed=1., delay=1.8), go("post_one", (3.7, 5.75), (1.3, 6.6), *out, (-2.6, 7.), delay=2.3), go("guard_two", (7.9, 4.95), (5.0, 4.95), (3.5, 6.2), (1.6, 6.8), *out, (-1.3, 6.6), speed=1.35, delay=2.)],
        12: [go("guard", (5.6, 5.85), face=E, delay=.1), pose("guard", "protest", .7), shot(5.8, 5.2, 7.4, 15, -4, .9, 1.4), beat(.7)],
        13: [face("magistrate", W), emote("magistrate", "Anger"), pose("magistrate", "order", .2), snd("kimpact_footstep_wood_002_20"), shot(5.95, 4.4, 7.2, 13, -3, .95, shift=(0, -.65)), shot(5.95, 4.4, 6.8, 13, -3, .95, 4., (0, -.6), .05)],
        14: [go("guard", (5.15, 6.1), face=E, keep=True, speed=.9), shot(5.0, 6., 6.6, 15, -4, .8, 1.2), shot(4.7, 6., 7.6, 16, -4, .8, 2.4, delay=1.5), beat(.6), go("guard", (3.6, 6.5), *out, (-1.6, 7.15), speed=1.35, delay=1.2)],
        # The doors shut on the two of them. The Magistrate goes to the table and lifts the blade.
        15: [shot(4.9, 4.4, 13.6, 19, -8, 1.), shot(6.0, 4.3, 13., 19, -8, 1.1, 5., delay=.05), go("post_two", (.95, 6.4), (-.75, 6.4), delay=1.9),
             *door(3.7, False, .55), snd("metal_metal_slam_01_20", 4.2), go("magistrate", (7.2, 4.2), TABLE, face=E, speed=.9, delay=3.2), go("player_bound", MARK, face=E, delay=4.8),
             shot(8.9, 5.0, 6.2, 16, 4, .8, delay=5.8), pose("magistrate", "take_blade", 7.8, marks={3: [snd("kimpact_impactmetal_light_003_20")], 4: [piece("Dagger", show=False)], -1: [pose("magistrate", "blade")]}), shot(9.2, 5.0, 4.6, 14, 3, .9, 2.4, delay=7.5), beat(8.8)],
        16: [piece("Dagger", show=False), pose("magistrate", "blade"), emote("player_bound", "Exclaim"), go("player_bound", (7.3, 5.75), face=E, delay=.2), shot(7.0, 6., 5.8, 14, -6, .87), shot(7.2, 5.9, 5.5, 14, -6, .87, 2.2, delay=.05)],
        17: [face("magistrate", W), shot(8.2, 5.3, 6.6, 13, 8, .8), shot(8.3, 5.3, 6., 13, 8, .8, 8., delay=.05)],
        # Thrown back on the table. The Magistrate says the rest beside the Player and crosses to the steps in line 19, not behind the Player while speaking.
        18: [face("magistrate", E), pose("magistrate", "throw_blade", .3, marks={4: [piece("Dagger", (.05, .23, 0), (0, 0, 8), 0.), piece("Dagger", LAID["move"], LAID["turn"], .18, .02), snd("kimpact_impactmetal_medium_001_20", .18), go("player_bound", (7.1, 5.78), face=E, keep=True, speed=.7, delay=.25)]}), beat(1.1),
             go("magistrate", (8.45, 4.85), face=W, speed=.8, delay=1.1), shot(7.8, 5.2, 7., 14, 5, .85, 3.2, delay=1.)],
        19: [piece("Dagger", LAID["move"], LAID["turn"]), go("magistrate", (7.6, 4.3), STEPS, face=E, speed=.95, delay=.2), face("player_bound", W, 1.4), shot(7.0, 5.9, 5.8, 14, -8, .75), shot(7.0, 5.9, 5.4, 14, -8, .75, 4., delay=.05)],
        20: [go("magistrate", SIDE, face=W, speed=.9, delay=.2), shot(5.0, 4.9, 11.4, 17, 4, 1.), *door(1.3), snd("krpg_dooropen_1_20", 1.2), go("guard_two", (-.6, 6.58), (.9, 6.5), (4.6, 5.7), face=E, speed=1.5, delay=1.2), go("guard", (-.6, 7.1), (.9, 7.1), (3.7, 6.35), POST, face=E, speed=1.35, delay=2.), beat(.4)],
        # The Player runs for the steps. The Captain is in the way first, and that ends the line. Nobody is touched.
        21: [emote("player_bound", "Alarm"), face("player_bound", W), shot(6.0, 5.0, 7.4, 14, -5, .85), beat(1.), go("guard_two", (6.2, 5.2), face=E, speed=1.45, delay=.8),
             go("player_bound", IRONS, face=W, speed=1.4, delay=1.75), snd("kimpact_footstep_wood_003_20", 1.95), snd("kimpact_impactmetal_light_000_20", 2.), emote("player_bound", "Exclaim", 2.3)],
        22: [go("player_bound", IRONS, face=W, speed=1.4), go("guard_two", (6.2, 5.2), face=E, speed=1.45, wait=True), face("magistrate", E), shot(5.8, 4.6, 7.4, 12, -5, 1.), shot(5.8, 4.5, 6.8, 12, -5, 1.05, 5., delay=.05), go("guard", POST, face=E, speed=1.35)],
    }
    # The irons: under the hands of `fasten`, which cover the wrists from this picture on.
    FASTEN = 3
    swap = [gone("player_bound"), put("player_chained", *IRONS, W), snd("kimpact_impactmetal_light_004_20"), snd("lock_lockeddoorhandlejiggle_20", .12)]
    # The Captain is already in front of the Player, so the irons follow at once. Then the way out in single file: the Magistrate, the Player, the Guard, and the Captain last. Both soldiers go round behind the Player.
    end = [pose("magistrate", "order"), shot(6.6, 5.1, 6., 13, 0, .85, 1.), go("guard_two", (6.4, 5.22), face=E), pose("guard_two", "fasten", .75, marks={FASTEN: swap}, otherwise=swap),
           go("guard", (5.2, 4.5), (7.1, 4.45), (7.55, 5.55), face=W, speed=1.3, delay=.3), go("magistrate", (5.2, 4.3), (4.6, 5.4), (3.6, 6.3), *out, face=W, speed=.86, delay=1.5), go("guard_two", (6.9, 4.5), (8.2, 4.65), face=W, delay=2.5), shot(4.0, 5.0, 12., 18, 5, .95, 4.6, (0, -.3), 3.),
           go("player_chained", (6.2, 5.75), (3.6, 6.4), *out, face=W, speed=.68, delay=3.5), go("guard", (6.2, 5.8), (3.6, 6.45), *out, face=W, speed=.68, delay=3.75),
           go("guard_two", (6.6, 5.6), (3.7, 6.4), *out, face=W, speed=.72, delay=4.9), beat(8.4)]
    return "court_room", lines, end, 1.2


def tavern():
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
    # The drinks. The Father stands behind the bar and the Magistrate before it, 0.96 m apart, and the camera looks along the bar from
    # the hearth's end, so both are in profile with the cups between them. A cup is on the bar or in a hand: the loose one goes on the
    # picture that has it in the hand and is back on the picture that lets it go. Nothing on the bar slides.
    BAR, GUEST = (6.05, 1.89), (6.05, 2.85)
    along = lambda near, far, seconds, t=None: [shot(6.0, 2.36, far, 8, 84, .95, delay=t), shot(6.0, 2.36, near, 8, 84, .95, seconds, delay=(t or 0) + .05)]
    def up(who, cup, t, then="cup"):
        if frames(who, "cup_up"): return pose(who, "cup_up", t, marks={3: [piece(cup, show=False)], -1: [pose(who, then)]})
        return pose(who, "cup", t, [piece(cup, show=False)])
    def down(who, cup, t=None):
        if frames(who, "cup_down"): return [pose(who, "cup_down", t, marks={5: [piece(cup)]})]
        return [pose(who, "stand", t), piece(cup, delay=t)]
    def pour(t):
        if frames("father", "pour_two") == 26: return pose("father", "pour_two", t, marks={3: [piece("Bottle", show=False)], 23: [piece("Bottle")]})
        return pose("father", "pour_two", t, [piece("Bottle", show=False)], marks={-1: [piece("Bottle")]})
    poured, lift = length("father", "pour_two"), length("father", "cup_up", .3)
    CLINK = 4 if frames("father", "toast") == 12 else 2       # the picture of toast on which the cups touch
    # A short rest after the toast and one after the drink. The Magistrate drinks a breath later.
    REST, HELD = .4, .4
    toast = lambda t: [pose(who, "toast", t, marks={**({CLINK: [clink(None)]} if who == "father" else {}), -1: [pose(who, "cup"), pose(who, "drink", REST + late, marks={-1: [pose(who, "cup"), *down(who, cup, HELD)]})]})
        for who, late, cup in (("father", 0, "CupFather"), ("magistrate", .18, "CupMagistrate"))]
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
        3: [go("guard_two", (2.5, 1.05), (1.75, 1.05), face=E), face("mother", "father"), go("father", BAR, face=W), up("father", "CupFather", 1.), *down("father", "CupFather", round(1. + lift + .7, 2)), shot(6.2, 2.1, 6.1, 14, 4, .85), shot(6.2, 2.0, 5.4, 14, 4, .9, 5., delay=.05), face("mother", W, 3.)],
        4: [piece("DoorWest", seconds=.8, delay=.5), piece("DoorEast", seconds=.8, delay=.6), piece("CupFather"), go("father", (4.1, 1.35), (4.0, 2.15), face=W, speed=1.1), go("guard", (2.35, 4.25), (3.25, 3.5), (3.4, 2.75), face=E, speed=1.3, delay=1.2), emote("guard", "Exclaim", 3.1), beat(3.5),
            shot(3.6, 2.9, 7.4, 16, 0, .8), shot(3.5, 2.9, 6.3, 16, 0, .8, 9., delay=.05), face("guard_two", E, 4.4)],
        5: [*map(gone, crowd), go("magistrate", (2.93, 2.7), face=E), face("guard", "magistrate", .3), emote("magistrate", "Anger", .3), face("father", E, 1.6), shot(3.3, 2.9, 5.5, 14, 5, .8), shot(3.3, 2.9, 5., 14, 5, .8, 8., delay=.05)],
        6: [go("guard_two", (2.6, .95), (3.42, .65), face=W, delay=.2), go("guard", (3.25, 3.5), (2.35, 4.3), (1.6, 4.05), face=E, speed=1.2), pose("magistrate", "order", .9), face("father", "magistrate"), pose("player_chained", "lift_head", 2.6), beat(2.2), shot(3.3, 2.9, 6.4, 15, 0, .8), shot(3.5, 2.9, 5.7, 15, 0, .8, 9., delay=.05)],
        # The first round. The women step back from the bar as the Magistrate comes over.
        7: [go("guard_two", (4.25, .6), face=W, delay=.6), go("father", (4.1, 1.35), BAR, face=S, speed=1.1), go("magistrate", (3.8, 3.35), (5.2, 3.3), GUEST, face=N, speed=.9), shot(5.2, 2.6, 6.4, 17, 4, .85), shot(5.4, 2.6, 6., 17, 4, .85, 3., delay=.05),
            go("mother", (7.25, 3.7), face=W, delay=.2), go("cleric", (7.83, 3.7), face=W), *along(3.1, 3.4, 5., 2.7), pour(2.9), beat(round(2.9 + poured + .15, 2))],
        8: [up("father", "CupFather", .1), up("magistrate", "CupMagistrate", .3), *toast(round(.3 + lift + .2, 2)), beat(round(.6 + lift + toasted, 2))],
        9: [piece("CupFather"), piece("CupMagistrate"), shot(2.4, 3.75, 5.6, 14, -4, .7), shot(2.4, 3.75, 5.3, 14, -4, .7, 2., delay=.05), go("guard", (1.94, 3.72), face=E, speed=1.3), emote("player_chained", "Alarm", .3), both("hold_player", "guard", "player_chained", 2.22, 3.71, E, None, .5), pose("hold_player", "hold", .5 + length("hold_player", "play", 1.)),
            face("magistrate", W, 1.), face("father", W, 1.), shot(7.3, 3.7, 4.4, 13, -4, .8, delay=1.75), both("hold_mother", "mother", "cleric", 7.46, 3.7, W, 1.85, 1.9), pose("hold_mother", "hold", 2.7), emote("mother", "Alarm", 2.),
            shot(2.4, 3.75, 5.2, 14, -4, .7, delay=3.7), beat(3.9)],
        # The Guard steps back from the Player, clear of the picture for the rest of the scene.
        10: [go("magistrate", (5.2, 3.3), face=W, speed=.8, delay=.1), both("hold_player", "guard", "player_chained", 2.22, 3.71, E, .6), pose("hold_player", "release"), go("guard", (1.5, 4.45), face=E, speed=.8, keep=True, delay=.75), shot(4.0, 3.2, 7.2, 16, 3, .85), face("magistrate", "father", 5.8), face("father", "magistrate", 6.), beat(1.)],
        # The last round: no toast, and the Magistrate does not drink.
        11: [*along(2.8, 3.2, 8.), piece("Fire", seconds=5., energy=1.5), go("magistrate", GUEST, face=N, delay=.1), face("father", S), pour(.5), up("magistrate", "CupMagistrate", round(.7 + poured, 2), "cup_tremble"), up("father", "CupFather", round(.9 + poured, 2)),
             *down("magistrate", "CupMagistrate", round(2.7 + poured + lift, 2)), pose("father", "drink", round(1.2 + poured + lift, 2), marks={-1: [pose("father", "cup"), *down("father", "CupFather", .4)]}), beat(round(1.6 + poured + lift, 2))],
        # Farewells, at the end of the bar. He comes round it, she comes to meet him, and the Cleric after her.
        12: [pose("father", "stand"), piece("CupFather"), pose("magistrate", "stand"), piece("CupMagistrate"), piece("Bottle"), go("magistrate", (6.9, 3.0), face=E, delay=.3), go("guard_two", (2.6, 1.), (1.3, .95), face=E), go("father", (4.1, 1.4), (3.92, 2.3), (4.05, 3.3), face=E, speed=1.2), go("mother", (4.44, 3.3), face=W, speed=1.1, delay=.9), go("cleric", (5.55, 3.75), face=W, delay=1.6),
             shot(4.6, 2.9, 6.4, 15, 0, .8), shot(4.5, 3.2, 4.9, 14, 0, .78, 3., delay=.6), both("kiss", "father", "mother", 4.25, 3.3, E, kiss, 3.55), pose("cleric", "bow_head", 3.9, stays=True)]
             + (lambda k: [go("mother", (5.5, 3.0), face=W, delay=k + .1), go("father", (4.15, 3.85), face=E, delay=k + .1), go("cleric", (4.79, 3.85), face=W, delay=k + .1), both("hug_cleric", "father", "cleric", 4.46, 3.85, E, hug, k + 1.1),
                 *(lambda h: [go("father", (3.25, 3.72), face=W, delay=h), shot(2.9, 3.75, 5.6, 15, 0, .72, delay=h + .1), shot(2.8, 3.75, 5.2, 15, 0, .72, 4., delay=h + .15), pose("guard", "look_down", h + 1.9), beat(round(h + 1.2, 2))])(round(k + 1.1 + hug + .1, 2))])(round(3.55 + kiss, 2)),
        13: [go("father", (3.1, 3.72), face=W, delay=.3), shot(2.75, 3.72, 4.6, 14, 4, .72, 9.), go("cleric", (5.6, 3.95), (7.38, 3.55), face=W, delay=.3), go("mother", (6.8, 3.55), face=W, delay=2.)],
        14: [go("father", (2.74, 3.7), face=W), pose("father", "nod", 1.2), face("guard_two", E, 1.), shot(2.55, 3.72, 4.2, 13, 3, .74), shot(2.55, 3.72, 3.8, 13, 3, .74, 7., delay=.05), beat(.8)],
        15: [both("hug_player", "father", "player_chained", 2.64, 3.7, W), beat(1.8), shot(2.5, 3.72, 3.5, 12, -2, .76, 9.)],
        16: [go("father", (3.25, 3.7), face=W, keep=True), shot(2.65, 3.7, 5., 14, 3, .72), shot(2.65, 3.7, 4.5, 14, 3, .72, 9., delay=.05), face("guard", E, .8), beat(1.)],
        # He takes his place under the lamp. The Magistrate comes over, whispers, and walks away behind his back toward the far door.
        # The Captain takes over the Player and the Guard goes round behind the Father.
        17: [go("father", X, face=W), go("magistrate", (5.7, 3.05), (5.17, 4.72), face=W, speed=1., delay=.1), shot(4.2, 4.3, 6.6, 15, 3, .75), shot(4.4, 4.5, 5.8, 15, 3, .75, 6., delay=.05), emote("magistrate", "Ellipsis", 3.1), pose("father", "nod", 4.), pose("mother", "hand_to_mouth", 4.4, stays=True),
             go("magistrate", (4.95, 5.4), (3.2, 5.3), face=W, speed=.95, delay=4.3), go("guard_two", (2.4, 2.2), (1.75, 3.1), (1.7, 3.5), face=E, delay=1.5), go("guard", (2.2, 4.4), (3.5, 3.75), (5.0, 3.85), (5.36, 4.67), face=W, speed=1.15, delay=1.6), beat(6.2)],
    }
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
           face("cleric", E, 7.4), go("cleric", (1.95, 2.95), face=E, delay=7.4), shot(2.7, 2.7, 5.2, 15, 0, .72, 4.6, delay=6.2), beat(12.)]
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


def write(file, scene, lines, end, fade):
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
    path.write_text(text, encoding="utf8", newline="\n")
    print(file, len(lines), "lines,", text.count('id="cue_'), "cues")


# Name the files to write: "stage.py c1_court". Without a name it stops, so nobody writes over another room by accident.
FILES = {"c1_court": court, "c2_tavern": tavern, "c2_after": after, "c3_cell": cell}
if not sys.argv[1:] or any(name not in FILES for name in sys.argv[1:]): sys.exit("stage.py " + " | ".join(FILES))
for name in sys.argv[1:]: write(name, *FILES[name]())

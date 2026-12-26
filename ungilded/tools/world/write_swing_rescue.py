"""Writes the rescue on Swing hill (the OverrunScene "Rescue" and its people) into scenes/world/landmarks/o4_swing.tscn.

Run it again after changing the numbers here; it replaces what it wrote before.
Usage: python tools/world/write_swing_rescue.py
"""
import math
import re

PATH = "scenes/world/landmarks/o4_swing.tscn"
BEAT = "outer_swing_undead:after"
FLOOR = 3.5
WALK = 1.6
# Metres a second of each one's run clip. Who is not listed walks.
SPEED = {"captain": 3.5, "soldier_1": 3.3, "soldier_2": 3.3}
# Metres a second of the clip "walk", which has to be asked for by name.
PACE = {"captain": 1.08, "soldier_1": 0.98, "soldier_2": 0.98}
# soldier_1 is The Guard, the red-haired one. She also brings the Player into the court. soldier_2 says nothing.
ACTS = ["Stand", "Go", "Face", "Grip", "Bite", "Slay", "Lie", "Rise", "Cut", "Back", "Pose", "Hurt", "Hide", "DropLantern",
        "Shake", "Sound", "TakeLantern", "Rewind", "TakePlace", "Show", "Clear", "Glide"]
# Where the lantern fist is in each picture of the bite, and the fist of the search in its last pictures.
BITE_FISTS = {"lunge": [(96, 58), (97, 66), (119, 73), (130, 70), (133, 66), (128, 70), (124, 72), (121, 70), (118, 70), (118, 68), (120, 64), (116, 70), (121, 66)],
              "gnaw": [(117, 70), (119, 70), (124, 66), (127, 60), (126, 64), (121, 68)],
              "tear": [(128, 62), (120, 72), (113, 70), (120, 70), (127, 70), (140, 71), (153, 72)]}
# The whole bite in one clip, "bite_run" in npcs/bite, whose sprite.tres has its fists. Its numbers are the exports of OverrunScene.cs, from HILL_CLIPS.md;
# what is set here replaces them, by export name.
RUN = {}
# How far pale skin is held back under the moon, and the share of the moon's rim that everyone in the scene takes.
PALE_EASE, KEY_RIM_SHARE = 1.8, 0.15
# The picture of each walk, from 0, that is nearest to the creature standing.
REST = {"zombie-farmer": 7, "zombie-smith": 1, "zombie-shepherd": 1, "zombie-farmwife": 1, "zombie-carter": 1}
# Pictures, from 0, in which his body hides that fist.
BITE_HIDES = {"tear": [2, 3, 4, 5]}
SEARCH_FISTS = [(77, 80), (78, 68), (79, 66), (82, 62), (85, 56)]
# Her other hand, with the map, in the last pictures of the search, and the back of the other soldier, with the pack, as he leads the Friend.
MAP_FISTS = [(60, 82), (62, 83), (62, 80), (62, 80)]
PACK_BACKS = {"take": [(52, 74)], "walk": [(52, 74), (52, 75), (52, 75), (52, 75), (52, 75), (52, 74), (52, 74), (52, 75), (52, 75), (52, 75), (52, 75), (52, 74)]}
# Where that soldier has put the pack down beside him while the Captain speaks.
PACK_BY = (22.35, 13.3)
# Seconds into the search at which she has the map off the grass.
MAP_UP = 1.0
# The boys' packs on the grass, which the Guard goes through.
PACKS_AT, PACKS_SCALE = (20.32, 13.42), 1.0
# Metres the dropped lantern rolls: past the Player, so that it does not burn out his hands and face as he is tied.
LANTERN_ROLLS = 1.7
# The picture of the Guard tying the Player: the middle between the two, metres from there to each one, and its length.
TIE_X, TIE_Z, TIE_HALF, TIE_SECONDS = 19.67, 13.5, 0.32, 1.5
WHEN = ["Always", "PlayerStood", "PlayerFell"]

# The people, by actor name. To give one its own art, change its line in ART. The clips are side views, so they come in from
# the left or the right of the screen and never up or down it.
DEAD = 10
PEOPLE = [(f"Dead{i + 1}", f"dead_{i + 1}", "zombie") for i in range(DEAD)] + [("Limper", "limper", "one_armed"), ("Pair", "pair", "bite"), ("Tie", "tie", "tie"), ("Hold", "hold", "hold"), ("Lead", "lead", "lead"),
          ("SoldierOne", "soldier_1", "soldier_1"), ("SoldierTwo", "soldier_2", "soldier_2"), ("CaptainFigure", "captain", "captain"), ("BoundPlayer", "bound", "player_bound")]
ART = {"hold": "res://assets/sprites/npcs/hold_back/sprite.tres",
       "lead": "res://assets/sprites/npcs/lead_off/sprite.tres",
       "tie": "res://assets/sprites/npcs/tie/sprite.tres",
       "bite": "res://assets/sprites/npcs/bite/sprite.tres",
       "player_bound": "res://assets/sprites/npcs/player_bound/sprite.tres",
       "captain": "res://assets/sprites/npcs/garrison_captain/sprite.tres",
       "soldier_1": "res://assets/sprites/npcs/garrison_falchion/sprite.tres",
       "soldier_2": "res://assets/sprites/npcs/garrison_falchion_2/sprite.tres"}
# The clips of the boys getting up, once they are drawn.
PLAYER_RISE, FRIEND_RISE = "", ""


def stand(who, x, z, toward="", at=0.0):
    return dict(actor=who, act="Stand", x=x, z=z, toward=toward, at=at)


def go(who, x, z, toward="", at=0.0):
    return dict(actor=who, act="Go", x=x, z=z, toward=toward, at=at, speed=SPEED.get(who, WALK))


def walk(who, x, z, toward="", at=0.0):
    """The Guard and the Captain have put their blades away."""
    if who == "soldier_2":
        return dict(go(who, x, z, toward, at), speed=PACE[who], clip="walk")
    return dict(go(who, x, z, toward, at), speed=PACE[who], clip="walk_sheathed", then="stand_sheathed")


def pose(who, clip, at=0.0, then=""):
    return dict(act(who, "Pose", at), clip=clip, then=then)


def cut(x, z, distance, pitch, at=0.0, push=0.0, y=0.75):
    """The picture jumps to this point of the scene, seen from this far and from this many degrees up."""
    return dict(actor="", act="Cut", x=x, z=z, y=y, at=at, distance=distance, pitch=pitch, push=push)


def back(who, x, z, toward, at, speed):
    return dict(actor=who, act="Back", x=x, z=z, toward=toward, at=at, speed=speed)


def limp(who, x, z, toward="", at=0.0):
    return dict(go(who, x, z, toward, at), speed=0.35, clip="limp")


def lunge(who, x, z, toward, at):
    """The dead have no walk: a short quick lean onto someone."""
    return dict(go(who, x, z, toward, at), speed=2.2)


def led(who, x, z, at=0.0):
    """A boy at his soldier's pace. His own walk clip slows down to match."""
    return dict(go(who, x, z, at=at), speed=PACE["soldier_1"])


def turn(who, x, z, look, at=0.0):
    """Turn on the spot to the right (1) or the left (-1) of the screen."""
    return dict(stand(who, x, z, at=at), look=look)


def act(who, what, at=0.0, **more):
    return dict(actor=who, act=what, at=at, **more)


# Behind the boys as the camera sees it, so the boys pass in front of the soldiers. BETWEEN is the gap between the two boys,
# PACKS the Player's left side.
BEHIND_FRIEND, BETWEEN, PACKS = (20.9, 12.2), (19.9, 12.4), (18.75, 12.7)
# The game writes these three as the scene opens, from the places the fight left everyone in (OverrunPlan.cs). The marks of the steps
# after them are for a Friend who fell at (20.6, 13.2) and a Player who came to (19.35, 13.5); they move with the Friend.
LIVE = ["open", "bite", "rescue"]
# Where soldier_1, soldier_2 and the captain stand as those steps begin.
MARKS = [(21.95, 12.95), (23.0, 12.2), (17.2, 12.7)]


def thing(what, name, at=0.0):
    return dict(act("", what, at), thing=name)


def on_captain(at=0.0, push=0.1):
    """From low beside the boys, up at him."""
    return cut(17.9, 12.8, 4.4, 3, at, push, 0.95)


# Where the Friend stands with the other soldier behind him, and the middle of the picture of The Guard holding the Player back:
# the two start in it 0.36 m apart, The Guard on the left.
FRIEND_X, FRIEND_Z = 21.25, 13.15
HOLD_X, HOLD_AT, HOLD_SECONDS = TIE_X - TIE_HALF - 0.08, 0.9, 1.18
# In "packs": when the tying starts and when it is over.
TIE_AT, TIED = 2.05, 2.05 + TIE_SECONDS

STEPS = [(name, None, []) for name in LIVE] + [
    # The Guard cleans the blade and puts it away: the first good look at that face. Behind it the Friend gets up.
    ("captain", None, [
        cut(21.95, 12.95, 3.4, 8, 0, 0.12, 0.95), pose("soldier_1", "wipe_sheathe", 0.15, "stand_sheathed"), act("soldier_1", "Face", toward="friend"),
        cut(19.2, 13.1, 8.0, 12, 1.9, 0.08), pose("friend", "get_up_hurt", 2.1, "hold_arm"),
        pose("captain", "sheathe", 2.3, "stand_sheathed"), act("captain", "Face", toward="friend"), act("player", "Face", 2.9, toward="captain"),
        walk("captain", 17.9, 12.8, "friend", 3.3), on_captain(3.7)]),
    # The soldiers come round them. The Guard goes to the arm.
    ("arm", None, [
        cut(20.05, 13.0, 8.2, 12, 0, 0.06), walk("soldier_1", 21.35, 12.85, "friend", 0.1), walk("soldier_2", 22.4, 12.3, "friend", 0.4),
        act("friend", "Face", 0.5, toward="soldier_1"), act("captain", "Face", 1.3, toward="player")]),
    # Neither boy answers.
    ("doubt", None, [
        cut(20.0, 13.35, 4.0, 8, 0, 0.1, 0.9), act("player", "Face", 0.2, toward="friend"), act("friend", "Face", 0.55, toward="player"),
        act("player", "Face", 1.5, toward="captain"), on_captain(1.9)]),
    ("call", None, [
        cut(20.95, 13.1, 4.2, 8, 0, 0.0, 0.7), act("soldier_1", "Face", 0.1, toward="captain"), act("captain", "Face", 0.3, toward="soldier_1")]),
    # The mood turns on this one.
    ("look", None, [
        act("friend", "Face", toward="soldier_1"), act("soldier_1", "Face", toward="friend"), cut(20.85, 13.2, 3.5, 6, 0, 0.1, 0.75),
        act("player", "Face", toward="friend")]),
    ("verdict", None, [on_captain(), walk("captain", 17.35, 12.75, "player", 0.1)]),
    # The Guard steps between the boys and the other soldier draws the Friend away. She ties the Player's hands, then turns to the packs,
    # which the cut has put on the grass behind her.
    ("packs", None, [
        cut(20.3, 13.0, 7.4, 12, 0), walk("soldier_2", FRIEND_X + 0.64, FRIEND_Z, "friend", 0.1),
        dict(go("friend", FRIEND_X, FRIEND_Z, "player", 0.3), speed=0.62, clip_speed=0.62, clip="walk_hold_arm", then="hold_arm"),
        walk("soldier_1", 20.7, 12.6, at=0.0), walk("soldier_1", TIE_X + TIE_HALF, TIE_Z, "player", 0.95), act("player", "Face", 0.6, toward="friend"),
        cut(TIE_X + 0.1, TIE_Z, 4.1, 7, TIE_AT, 0.06, 0.78), dict(act("bound", "TakePlace", TIE_AT), other="player"), turn("bound", TIE_X - TIE_HALF, TIE_Z, 1, TIE_AT),
        act("bound", "Hide", TIE_AT + 0.02), act("soldier_1", "Hide", TIE_AT), turn("tie", TIE_X, TIE_Z, 1, TIE_AT), pose("tie", "play", TIE_AT + 0.02),
        dict(act("", "Sound", TIE_AT + 0.74), clip="step_grass"),
        thing("Show", "packs/Packs", TIE_AT), turn("bound", TIE_X - TIE_HALF, TIE_Z, 1, TIED), turn("soldier_1", TIE_X + TIE_HALF, TIE_Z, -1, TIED),
        pose("soldier_1", "stand_sheathed", TIED), act("tie", "Hide", TIED),
        cut(20.3, 13.3, 5.0, 8, TIED + 0.35, 0.05, 0.62), act("soldier_1", "Face", TIED + 0.35, toward="friend"), pose("soldier_1", "search_pack", TIED + 0.6),
        thing("Clear", "packs/Packs/Map", TIED + 0.6 + MAP_UP)]),
    ("sentence", None, [cut(17.35, 12.75, 4.0, 3, 0, 0.05, 0.95), pose("soldier_1", "stand_sheathed", 0.3),
        # Out of the picture she comes round behind the Player.
        walk("soldier_1", 19.6, 12.75, at=0.5), walk("soldier_1", HOLD_X - 0.28, TIE_Z, "player", 1.6)]),
    # The other soldier puts his blade away and lays a hand on the Friend's back, the Friend looks up, the Player starts for the Friend, and
    # The Guard takes hold of the Player from behind. The Friend himself waits out of the picture: his lantern on the grass shows only while he does.
    ("resist", None, [
        cut(20.35, 13.3, 5.6, 9, 0, 0.05, 0.75), thing("Clear", "packs/Packs"), thing("Show", "resist/PackBySoldier"),
        stand("friend", 12.5, 13.0), act("soldier_2", "Hide"), turn("lead", FRIEND_X + 0.16, FRIEND_Z, -1), pose("lead", "take"),
        turn("bound", TIE_X - TIE_HALF, TIE_Z, 1), turn("soldier_1", HOLD_X - 0.28, TIE_Z, 1), pose("soldier_1", "stand_sheathed"),
        turn("hold", HOLD_X, TIE_Z, 1, HOLD_AT), pose("hold", "play", HOLD_AT + 0.02), act("player", "Hide", HOLD_AT), act("soldier_1", "Hide", HOLD_AT),
        dict(act("", "Sound", HOLD_AT + 0.21), clip="step_grass"),
        turn("bound", TIE_X - TIE_HALF, TIE_Z, 1, HOLD_AT + HOLD_SECONDS), turn("soldier_1", HOLD_X - 0.28, TIE_Z, 1, HOLD_AT + HOLD_SECONDS),
        pose("soldier_1", "stand_sheathed", HOLD_AT + HOLD_SECONDS), act("hold", "Hide", HOLD_AT + HOLD_SECONDS)]),
    ("peace", None, [cut(21.25, 13.15, 4.7, 7, 0, 0.06, 0.8)]),
    # While the picture is on the Player, the other soldier takes up the pack.
    ("swear", None, [cut(19.3, 13.4, 4.7, 7, 0, 0.06, 0.8), act("player", "Face", toward="lead"), thing("Clear", "resist/PackBySoldier", 0.5), thing("Show", "../HeldPack", 0.5)]),
    ("answer", None, [cut(21.35, 13.15, 4.6, 7, 0, 0.05, 0.75), thing("Clear", "resist/PackBySoldier"), thing("Show", "../HeldPack")]),
    # All of them go left, to the road: the Captain, the Player with the Guard behind, then the Friend with the other soldier. Each boy looks
    # back at the other once. Then the swing and the lantern are left alone in the picture.
    ("led_off", None, [
        cut(20.3, 11.6, 13.0, 11, y=1.0), walk("captain", 12.5, 12.6, at=0.1),
        # The Guard makes room for the Player and falls in behind.
        walk("soldier_1", 19.15, 12.75, "player", 0.1),
        dict(go("player", 18.4, 13.4, "lead", 0.5), speed=0.67),
        dict(go("player", 12.6, 13.2, at=2.7), speed=0.8), walk("soldier_1", 13.6, 12.9, at=1.9),
        dict(go("lead", 13.4, 13.0, at=2.7), speed=0.8, clip="walk")]),
]
# The picture fades after this long and is black half a second later.
CLOSING_SECONDS = 12.2


def num(v):
    return f"{v:.4f}".rstrip("0").rstrip(".")


def write():
    out, moves = [], 0
    for name, actor, art in PEOPLE:
        out.append(f'[node name="{name}" type="Node3D" parent="."]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 19, {FLOOR}, 13)\n'
                   f'script = ExtResource("figure")\nActorId = &"{actor}"\nBeat = "{BEAT}"\nDefinition = ExtResource("{art}")\n'
                   'ActorScene = ExtResource("actor")\nLook = ExtResource("look")\nInFrame = false\n')
    fists = ", ".join(f"{x}, {y}" for x, y in SEARCH_FISTS)
    out.append('[node name="HeldDagger" type="MeshInstance3D" parent="." node_paths=PackedStringArray("Bearer")]\nvisible = false\nmaterial_overlay = SubResource("dagger_shine")\nmesh = ExtResource("dagger")\n'
               f'script = ExtResource("held")\nBearer = NodePath("../SoldierOne")\nClip = &"search_pack"\nFist = PackedVector2Array({fists})\n')
    fists = ", ".join(f"{x}, {y}" for x, y in MAP_FISTS)
    out.append('[node name="HeldMap" type="MeshInstance3D" parent="." node_paths=PackedStringArray("Bearer")]\nvisible = false\nmaterial_overlay = SubResource("dagger_shine")\nmesh = ExtResource("map")\n'
               f'script = ExtResource("held")\nBearer = NodePath("../SoldierOne")\nClip = &"search_pack"\nFist = PackedVector2Array({fists})\nLean = 80.0\nAlong = 0.0\nTip = 12.0\nLead = 0.62\nSize = 0.62\n')
    backs = ", ".join(f'&"{clip}": PackedVector2Array({", ".join(f"{x}, {y}" for x, y in at)})' for clip, at in PACK_BACKS.items())
    out.append('[node name="HeldPack" type="MeshInstance3D" parent="." node_paths=PackedStringArray("Bearer")]\nvisible = false\nmesh = ExtResource("pack_mesh")\n'
               f'script = ExtResource("held")\nBearer = NodePath("../Lead")\nFists = {{{backs}}}\nInHand = false\nLean = 0.0\nAlong = 0.0\nTip = 90.0\nLead = -0.14\nShift = Vector3(0, -0.2, 0)\nTurn = 25.0\n')
    steps = ", ".join(f'NodePath("{s[0]}")' for s in STEPS)
    pool = ", ".join(f'NodePath("../Dead{i + 1}")' for i in range(DEAD))
    fists_of = ", ".join(f'&"{clip}": PackedVector2Array({", ".join(f"{x}, {y}" for x, y in at)})' for clip, at in BITE_FISTS.items())
    hides_of = ", ".join(f'&"{clip}": PackedInt32Array({", ".join(map(str, at))})' for clip, at in BITE_HIDES.items())
    marks = ", ".join(f"{x}, {z}" for x, z in MARKS)
    out.append('[node name="Rescue" type="Node3D" parent="." node_paths=PackedStringArray("BiteStep", "RescueStep", "Pool", "OneArmed", "Pair", "Steps", "Opening", "Closing")]\n'
               f'script = ExtResource("mapscene")\nBeat = "{BEAT}"\nSteps = [{steps}]\nOpening = NodePath("open")\nClosing = NodePath("led_off")\n'
               f'BiteStep = NodePath("bite")\nRescueStep = NodePath("rescue")\nPool = [{pool}]\nOneArmed = NodePath("../Limper")\nPair = NodePath("../Pair")\n'
               f'Soldiers = Array[StringName]([&"soldier_1", &"soldier_2", &"captain"])\nSoldierSpeeds = PackedFloat32Array(3.3, 3.3, 3.5)\n'
               f'SoldierMarks = PackedVector2Array({marks})\n'
               f'PairFists = {{{fists_of}}}\nPairHides = {{{hides_of}}}\n'
               + "".join(f'{key} = {value}\n' for key, value in RUN.items())
               + 'RestPictures = Dictionary[String, int]({' + ", ".join(f'"{key}": {value}' for key, value in REST.items()) + '})\n'
               + f'PairBody = "zombie-farmer"\nHitFx = ExtResource("hit_fx")\nReach = 1.03\nKnockSeconds = 0.5\nSwingFromMiddle = 4.6\nLanternRolls = {LANTERN_ROLLS}\nClosingSeconds = {num(CLOSING_SECONDS)}\nPaleEase = {PALE_EASE}\nKeyRimShare = {KEY_RIM_SHARE}\n')
    for step, view, todo in STEPS:
        names = [f"{i + 1:02}_{m['actor'] or 'camera'}_{m['act'].lower()}" for i, m in enumerate(todo)]
        paths = '"Moves"' + (', "View"' if view else "")
        head = f'[node name="{step}" type="Node3D" parent="Rescue" node_paths=PackedStringArray({paths})]\nscript = ExtResource("step")\nId = &"{step}"\n'
        head += "Moves = [" + ", ".join(f'NodePath("{n}")' for n in names) + "]\n"
        if view:
            head += f'View = NodePath("View")\nViewDistance = {num(view[2])}\n'
        out.append(head)
        if view:
            out.append(f'[node name="View" type="Marker3D" parent="Rescue/{step}"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {num(view[0])}, {FLOOR + 0.9}, {num(view[1])})\n')
        for n, m in zip(names, todo):
            paths = ' node_paths=PackedStringArray("Thing")' if m.get("thing") else ""
            node = f'[node name="{n}" type="Marker3D" parent="Rescue/{step}"{paths}]\n'
            if "x" in m:
                k = m.get("look", 0)
                basis = f"0, 0, {-k}, 0, 1, 0, {k}, 0, 0" if k else "1, 0, 0, 0, 1, 0, 0, 0, 1"
                node += f'transform = Transform3D({basis}, {num(m["x"])}, {num(FLOOR + m.get("y", 0))}, {num(m["z"])})\n'
            node += f'script = ExtResource("move")\n' + (f'Actor = &"{m["actor"]}"\n' if m["actor"] else "")
            if ACTS.index(m["act"]):
                node += f'Act = {ACTS.index(m["act"])}\n'
            if m.get("when"):
                node += f'When = {WHEN.index(m["when"])}\n'
            if m["act"] == "Cut":
                node += f'Distance = {num(m["distance"])}\nPitch = {num(m["pitch"])}\n' + (f'PushIn = {num(m["push"])}\n' if m["push"] else "")
            if m.get("at"):
                node += f'At = {num(m["at"])}\n'
            if m.get("speed", WALK) != WALK:
                node += f'Speed = {num(m["speed"])}\n'
            if m.get("clip_speed"):
                node += f'ClipSpeed = {num(m["clip_speed"])}\n'
            if m.get("thing"):
                node += f'Thing = NodePath("../../{m["thing"]}")\n'
            for key in ("toward", "other", "clip", "then"):
                if m.get(key):
                    node += f'{key.capitalize()} = &"{m[key]}"\n'
            out.append(node)
    out.append(f'[node name="Packs" parent="Rescue/packs" instance=ExtResource("player_pack")]\ntransform = Transform3D({PACKS_SCALE}, 0, 0, 0, {PACKS_SCALE}, 0, 0, 0, {PACKS_SCALE}, {PACKS_AT[0]}, {FLOOR}, {PACKS_AT[1]})\n'
               'visible = false\n')
    out.append(f'[node name="PackBySoldier" type="MeshInstance3D" parent="Rescue/resist"]\ntransform = Transform3D(0.94, 0, -0.342, 0, 1, 0, 0.342, 0, 0.94, {PACK_BY[0]}, {FLOOR}, {PACK_BY[1]})\n'
               'visible = false\nmesh = ExtResource("pack_mesh")\n')
    return "\n".join(out)


with open(PATH, encoding="utf-8", newline="") as f:
    text = f.read().replace("\r\n", "\n")
for start in ('[node name="Biter"', '[node name="Dead1"'):
    if start in text:
        text = text[:text.index(start)]
for old in ("plague", "soldier", "dead_behind", "biter", "dead_left", "dead_right", "limper"):
    text = re.sub(rf'\[ext_resource [^\n]*id="{old}"\]\n', "", text)
text = text.rstrip("\n") + "\n\n" + write()
for key, kind, path in [("mapscene", "Script", "res://scripts/world/scenes/OverrunScene.cs"), ("step", "Script", "res://scripts/world/scenes/SceneStep.cs"),
                        ("move", "Script", "res://scripts/world/scenes/SceneMove.cs"), ("held", "Script", "res://scripts/world/scenes/HeldThing.cs"),
                        ("dagger", "ArrayMesh", "res://assets/models/scenery/story/dagger.res"),
                        ("hit_fx", "PackedScene", "res://scenes/fx/spells/hd/feat-hit-bludgeoning.tscn"), ("map", "ArrayMesh", "res://assets/models/scenery/story/court_map.res"), ("pack_mesh", "ArrayMesh", "res://assets/models/scenery/story/player_pack.res"),
                        ("player_pack", "PackedScene", "res://scenes/world/landmarks/player_pack.tscn")] + [(k, "Resource", v) for k, v in ART.items()]:
    line = f'[ext_resource type="{kind}" path="{path}" id="{key}"]'
    old = re.search(rf'\[ext_resource [^\n]*id="{key}"\]', text)
    text = text.replace(old.group(0), line) if old else text.replace("\n[sub_resource", f"\n{line}\n[sub_resource", 1).replace(f"\n\n{line}", f"\n{line}\n", 1)
if 'id="dagger_shine"' not in text:
    # A little cold light over the blade, or it is lost against the trees at night.
    text = text.replace("\n[node name", """
[sub_resource type="StandardMaterial3D" id="dagger_shine"]
transparency = 1
blend_mode = 1
shading_mode = 0
albedo_color = Color(0.3, 0.33, 0.38, 1)

[node name""", 1)
people = ", ".join(f'NodePath("{p[0]}")' for p in PEOPLE)
text = re.sub(r'NodePath\("DeadWest"\)[^\]]*\]', f'NodePath("DeadWest"), {people}]', text, count=1)
if '"Scenes"' not in text.split("[node name", 2)[1]:
    text = text.replace('"Stands", "Trees")]', '"Stands", "Scenes", "Trees")]', 1).replace('\nTrees = [', '\nScenes = [NodePath("Rescue")]\nTrees = [', 1)
with open(PATH, "w", encoding="utf-8", newline="\n") as f:
    f.write(text)

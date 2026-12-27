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
# The back of the other soldier, with the pack, as he leads the Friend.
PACK_BACKS = {"wait": [(52, 74)] * 4, "walk": [(52, 74), (52, 75), (52, 75), (52, 75), (52, 75), (52, 74), (52, 74), (52, 75), (52, 75), (52, 75), (52, 75), (52, 74)]}
# Seconds into the search at which she has the map off the grass.
MAP_UP = 1.0
# Metres the dropped lantern rolls: past the Player, so that it does not burn out his hands and face as he is tied.
LANTERN_ROLLS = 1.7
WHEN = ["Always", "PlayerStood", "PlayerFell"]

# The people, by actor name. To give one its own art, change its line in ART. The clips are side views, so they come in from
# the left or the right of the screen and never up or down it.
DEAD = 10
PEOPLE = [(f"Dead{i + 1}", f"dead_{i + 1}", "zombie") for i in range(DEAD)] + [("Limper", "limper", "one_armed"), ("Pair", "pair", "bite"), ("Kneel", "kneel", "kneel"), ("KneelWatch", "kneel_watch", "kneel_watch"), ("HandOver", "hand_over", "hand_over"),
          ("Hold", "hold", "hold"), ("Lead", "lead", "lead"), ("WatchAxe", "watch_axe", "watch_axe"), ("WatchHalberd", "watch_halberd", "watch_halberd"),
          ("SoldierOne", "soldier_1", "soldier_1"), ("SoldierTwo", "soldier_2", "soldier_2"), ("CaptainFigure", "captain", "captain")]
ART = {"hold": "res://assets/sprites/npcs/hold_player_rope/sprite.tres",
       "lead": "res://assets/sprites/npcs/lead_off/sprite.tres",
       "kneel": "res://assets/sprites/npcs/kneel_rope/sprite.tres",
       "kneel_watch": "res://assets/sprites/npcs/kneel_watch/sprite.tres",
       "hand_over": "res://assets/sprites/npcs/hand_over/sprite.tres",
       "watch_axe": "res://assets/sprites/npcs/garrison_axe/sprite.tres",
       "watch_halberd": "res://assets/sprites/npcs/garrison_halberd/sprite.tres",
       "bite": "res://assets/sprites/npcs/bite/sprite.tres",
       "captain": "res://assets/sprites/npcs/garrison_captain/sprite.tres",
       "soldier_1": "res://assets/sprites/npcs/garrison_falchion/sprite.tres",
       "soldier_2": "res://assets/sprites/npcs/garrison_falchion_2/sprite.tres"}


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
    """The face stays where it is, and the feet keep to the ground at this slower pace."""
    return dict(actor=who, act="Back", x=x, z=z, toward=toward, at=at, speed=speed, clip="walk_sheathed", clip_speed=PACE[who], eases=0.2, then="stand_sheathed")


def turn(who, x, z, look, at=0.0):
    """Turn on the spot to the right (1) or the left (-1) of the screen."""
    return dict(stand(who, x, z, at=at), look=look)


def act(who, what, at=0.0, **more):
    return dict(actor=who, act=what, at=at, **more)


# The game writes these three as the scene opens, from the places the fight left everyone in (OverrunPlan.cs). The marks of the steps
# after them are for a Friend who fell at FRIEND; they move with the Friend.
LIVE = ["open", "bite", "rescue"]
# Where soldier_1, soldier_2 and the captain stand as those steps begin.
MARKS = [(20.87, 13.2), (22.75, 13.15), (18.0, 12.3)]
# Where the two lie in those steps.
FRIEND, PLAYER = (21.95, 13.15), (19.57, 13.5)


def thing(what, name, at=0.0):
    return dict(act("", what, at), thing=name)


# The middle of the picture of The Guard and the Player, on their knees and later standing, of the Friend and his soldier, and where these two come to as he is hauled away.
# Then the Captain between the boys, one step nearer to the Friend, and out of the way, the Player's pack, and the two who keep watch.
PAIR, LEAD, PULLED = (19.25, 13.5), (22.23, 13.15), (22.83, 13.15)
CAPTAIN, NEAR, ASIDE, BAG = (20.85, 12.6), (21.11, 12.6), (20.75, 12.0), (17.7, 13.75)
AXE, HALBERD = (24.5, 11.8), (17.1, 11.9)


def show(who, x, z, look, clip, at=0.0, then=""):
    """a joined picture takes the place of its two people"""
    return [turn(who, x, z, look, at), pose(who, clip, at + 0.02, then)]


# Nothing closer than 5.0 m, and no pushing in. People who don't touch keep 0.1 m of clear space between them.
def group(at=0.0, distance=7.9):
    return cut(20.8, 13.1, distance, 10, at, 0.0, 0.7)


def captain_shot(at=0.0):
    return cut(20.8, 12.6, 7.4, 5, at, 0.0, 0.85)


def slow(move, speed, of):
    """slower than the walk was drawn for, with the feet still on the ground"""
    return dict(move, speed=speed, clip="walk", clip_speed=of, eases=0.2)


STEPS = [(name, None, []) for name in LIVE] + [
    # "Easy, lads. It is over. Soldier, see to that arm." He passes behind the two and stops between the boys. The Guard cleans the blade, puts it away and goes round behind the Player. Then she has him up on his knees.
    ("captain", None, [
        cut(20.0, 13.0, 6.7, 6, 0, 0.0, 0.6), walk("captain", *CAPTAIN, "player", 0.1), pose("soldier_1", "wipe_sheathe", 0.0, "stand_sheathed"), walk("soldier_1", 19.1, 13.1, "player", 1.5),
        turn("friend", *FRIEND, 1), turn("watch_axe", *AXE, -1), turn("watch_halberd", *HALBERD, 1),
        group(3.2, 8.7), act("soldier_1", "Hide", 3.2), act("player", "Hide", 3.2), *show("kneel", *PAIR, 1, "pull_up", 3.2, "free")]),
    # "You are no wildfolk. Where do you hail from?" The other soldier helps the Friend up and keeps hold of him.
    ("arm", None, [
        cut(20.85, 13.1, 7.8, 9, 0, 0.0, 0.7), stand("friend", 12.5, 13.0), act("soldier_2", "Hide"), *show("lead", *LEAD, 1, "help_up", 0.0, "stand"),
        act("captain", "Face", 0.2, toward="lead"), act("captain", "Face", 1.5, toward="player")]),
    # No answer.
    ("doubt", None, [cut(20.8, 13.35, 7.6, 8, 0, 0.0, 0.7), captain_shot(1.9)]),
    # "Aurenthal, then. By the Royal Codes, you stand in breach of the Closing. Bind them." Its cue is on the line after, so that these words have been read. He goes one step towards the Friend.
    ("bind", None, [captain_shot(), act("captain", "Face", 0.1, toward="player"), cut(22.2, 13.15, 5.4, 6, 1.2, 0.0, 0.75), *show("lead", *LEAD, -1, "wait", 1.2), walk("captain", *NEAR, "lead", 1.3),
        act("kneel", "Hide", 1.25), cut(19.4, 13.5, 5.7, 7, 2.5, 0.0, 0.6), *show("kneel", *PAIR, 1, "tie", 2.5), thing("Show", "bind/Pack", 2.5),
        # "Sir! A moment! Look at the boy's arm." She has gone round behind him.
        group(4.2), pose("kneel", "back", 4.2, "tied"), act("captain", "Face", 4.55, toward="player"), act("captain", "Face", 5.4, toward="lead")]),
    # "A foul affliction..."
    ("look", None, [act("captain", "Face", toward="lead"), cut(22.1, 13.15, 5.0, 6, 0, 0.0, 0.75)]),
    # "'Tis a corruption beyond the means of our treatments..." He looks at the Friend.
    ("verdict", None, [act("captain", "Face", toward="lead"), cut(21.8, 12.8, 5.4, 4, 0, 0.0, 0.95)]),
    # Before "And look here sir". The halberd soldier takes over the Player, she kneels at the bag.
    ("packs", None, [
        group(0, 8.3), dict(go("watch_halberd", 18.5, 13.0, "player"), speed=1.13, clip="walk"), cut(18.4, 13.5, 5.8, 8, 1.4, 0.0, 0.7), act("kneel", "Hide", 1.4), act("watch_halberd", "Hide", 1.4),
        *show("kneel_watch", *PAIR, 1, "take", 1.4, "hold"), turn("soldier_1", 18.03, 13.6, -1, 1.4), pose("soldier_1", "search_bag", 1.5), thing("Clear", "bind/Pack/Map", 1.5 + MAP_UP),
        # "And look here sir, a dagger with no guildmark, and a map of the city sewers." The Captain turns to her as she comes round behind the Player. She shows him both things and hands them over.
        cut(22.1, 13.0, 5.2, 5, 4.7, 0.0, 0.8), turn("soldier_1", 18.6, 12.85, 1, 4.7), walk("soldier_1", 20.11, 12.85, "captain", 4.75), walk("captain", 21.11, 12.85, "soldier_1", 4.9),
        cut(20.75, 13.0, 6.8, 8, 6.0, 0.0, 0.75), pose("soldier_1", "show_dagger", 6.4), pose("soldier_1", "show_map", 8.05),
        act("soldier_1", "Hide", 9.6), act("captain", "Hide", 9.6), *show("hand_over", 20.59, 12.85, 1, "give", 9.6)]),
    # "The one with rot is to be taken... The other shall be brought before The Magistrate..." While the picture is on him and the Friend she goes back to the Player. In the next one the Player is on his feet and she has him by the arm.
    ("sentence", None, [
        cut(22.15, 12.95, 5.2, 5, 0, 0.0, 0.85), act("hand_over", "Hide"), turn("captain", 21.11, 12.85, 1), turn("soldier_1", 20.11, 12.85, -1), walk("soldier_1", 18.9, 12.9, at=0.02),
        group(2.4, 8.2), act("captain", "Face", 2.4, toward="player"), act("kneel_watch", "Hide", 2.4), act("soldier_1", "Hide", 2.4), *show("hold", *PAIR, 1, "hold", 2.4), turn("watch_halberd", *HALBERD, 1, 2.4)]),
    # "Unhand him! Where he goes, I go!" The Captain steps back out of the line. The soldier hauls the Friend two steps to the right, both strain apart.
    ("resist", None, [
        cut(21.0, 13.3, 8.2, 9, 0, 0.0, 0.75), act("soldier_1", "Hide"), act("kneel_watch", "Hide"), turn("hold", *PAIR, 1), back("captain", *ASIDE, "player", 0.0, 0.9), *show("lead", *LEAD, 1, "pull"), dict(go("lead", *PULLED, at=0.02), speed=0.45, clip="pull", then="tug"),
        pose("hold", "strain", 0.2, "struggle"), turn("watch_halberd", *HALBERD, 1)]),
    # "Peace, give them no cause to draw steel."
    ("peace", None, [cut(22.55, 13.15, 5.5, 7, 0, 0.0, 0.8), dict(pose("lead", "give_in", 0.0, "given"), after_loop=True), dict(pose("hold", "sag", 0.0, "hold"), after_loop=True)]),
    # "I will come for you. I swear it!"
    ("swear", None, [cut(19.2, 13.4, 5.7, 7, 0, 0.0, 0.8), pose("hold", "hold")]),
    # "See that you do."
    ("answer", None, [cut(22.6, 13.15, 5.4, 7, 0, 0.0, 0.75), thing("Clear", "bind/Pack"), thing("Show", "../HeldPack"), *show("lead", *PULLED, -1, "wait"), act("captain", "Face", 0.05, toward="lead")]),
    # All go left. The halberd soldier leads the way, then the Player and The Guard, the Friend and his soldier, the axe soldier, the Captain last. The lantern stays in the grass.
    ("led_off", None, [
        cut(20.6, 11.6, 16.0, 11, y=1.0), dict(go("hold", 11.6, 13.3, at=0.2), speed=0.8, clip="walk"), dict(go("watch_halberd", 11.0, 12.4, at=0.1), speed=1.13, clip="walk"), dict(go("lead", 14.2, 13.0, at=1.3), speed=0.8, clip="walk"),
        slow(go("watch_axe", 14.6, 12.4, at=2.8), 0.89, 0.89), act("captain", "Face", 1.2, toward="lead"), dict(slow(go("captain", 14.8, 11.9, at=9.0), 0.9, 1.08), clip="walk_sheathed", then="stand_sheathed")]),
    # The same in the mirrored scene, where the Friend is nearer to the road: the axe soldier leads the way, then the Friend and his soldier, the Player and The Guard, the halberd soldier, the Captain last.
    ("led_off_turned", None, [
        cut(20.6, 11.6, 16.0, 11, y=1.0), slow(go("watch_axe", 11.0, 12.4, at=0.1), 0.89, 0.89), dict(go("lead", 11.6, 13.0, at=0.2), speed=0.8, clip="walk"), dict(go("hold", 13.0, 13.3, at=0.5), speed=0.8, clip="walk"),
        slow(go("watch_halberd", 15.0, 12.4, at=1.6), 0.9, 1.13), act("captain", "Face", 1.2, toward="lead"), act("captain", "Face", 5.0, toward="hold"), dict(slow(go("captain", 15.0, 11.9, at=9.0), 0.9, 1.08), clip="walk_sheathed", then="stand_sheathed")]),
]
CLOSING_SECONDS = 13.2


def num(v):
    return f"{v:.4f}".rstrip("0").rstrip(".")


def write():
    out, moves = [], 0
    for name, actor, art in PEOPLE:
        out.append(f'[node name="{name}" type="Node3D" parent="."]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 19, {FLOOR}, 13)\n'
                   f'script = ExtResource("figure")\nActorId = &"{actor}"\nBeat = "{BEAT}"\nDefinition = ExtResource("{art}")\n'
                   'ActorScene = ExtResource("actor")\nLook = ExtResource("look")\nInFrame = false\n')
    backs = ", ".join(f'&"{clip}": PackedVector2Array({", ".join(f"{x}, {y}" for x, y in at)})' for clip, at in PACK_BACKS.items())
    out.append('[node name="HeldPack" type="MeshInstance3D" parent="." node_paths=PackedStringArray("Bearer")]\nvisible = false\nmesh = ExtResource("pack_mesh")\n'
               f'script = ExtResource("held")\nBearer = NodePath("../Lead")\nFists = {{{backs}}}\nInHand = false\nLean = 0.0\nAlong = 0.0\nTip = 90.0\nLead = -0.14\nShift = Vector3(0, -0.2, 0)\nTurn = 25.0\n')
    steps = ", ".join(f'NodePath("{s[0]}")' for s in STEPS)
    pool = ", ".join(f'NodePath("../Dead{i + 1}")' for i in range(DEAD))
    fists_of = ", ".join(f'&"{clip}": PackedVector2Array({", ".join(f"{x}, {y}" for x, y in at)})' for clip, at in BITE_FISTS.items())
    hides_of = ", ".join(f'&"{clip}": PackedInt32Array({", ".join(map(str, at))})' for clip, at in BITE_HIDES.items())
    marks = ", ".join(f"{x}, {z}" for x, z in MARKS)
    out.append('[node name="Rescue" type="Node3D" parent="." node_paths=PackedStringArray("BiteStep", "RescueStep", "Pool", "OneArmed", "Pair", "Steps", "Opening", "Closing", "ClosingTurned")]\n'
               f'script = ExtResource("mapscene")\nBeat = "{BEAT}"\nSteps = [{steps}]\nOpening = NodePath("open")\nClosing = NodePath("led_off")\nClosingTurned = NodePath("led_off_turned")\n'
               f'BiteStep = NodePath("bite")\nRescueStep = NodePath("rescue")\nPool = [{pool}]\nOneArmed = NodePath("../Limper")\nPair = NodePath("../Pair")\n'
               f'Soldiers = Array[StringName]([&"soldier_1", &"soldier_2", &"captain"])\nSoldierSpeeds = PackedFloat32Array(3.3, 3.3, 3.5)\n'
               f'SoldierMarks = PackedVector2Array({marks})\nWrittenFor = Vector2({FRIEND[0]}, {FRIEND[1]})\nPlayerMark = Vector2({PLAYER[0]}, {PLAYER[1]})\n'
               f'PairFists = {{{fists_of}}}\nPairHides = {{{hides_of}}}\n'
               + "".join(f'{key} = {value}\n' for key, value in RUN.items())
               + 'RestPictures = Dictionary[String, int]({' + ", ".join(f'"{key}": {value}' for key, value in REST.items()) + '})\n'
               + f'PairBody = "zombie-farmer"\nHitFx = ExtResource("hit_fx")\nReach = 1.03\nKnockSeconds = 0.5\nSwingFromMiddle = 5.6\nLanternRolls = {LANTERN_ROLLS}\nClosingSeconds = {num(CLOSING_SECONDS)}\nPaleEase = {PALE_EASE}\nKeyRimShare = {KEY_RIM_SHARE}\n')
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
            if m.get("eases"):
                node += f'Eases = {num(m["eases"])}\n'
            if m.get("thing"):
                node += f'Thing = NodePath("../../{m["thing"]}")\n'
            if m.get("after_loop"):
                node += "AfterLoop = true\n"
            for key in ("toward", "other", "clip", "then"):
                if m.get(key):
                    node += f'{key.capitalize()} = &"{m[key]}"\n'
            out.append(node)
    out.append(f'[node name="Pack" parent="Rescue/bind" instance=ExtResource("player_pack")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {BAG[0]}, {FLOOR}, {BAG[1]})\nvisible = false\n')
    return "\n".join(out)


with open(PATH, encoding="utf-8", newline="") as f:
    text = f.read().replace("\r\n", "\n")
for start in ('[node name="Biter"', '[node name="Dead1"'):
    if start in text:
        text = text[:text.index(start)]
for old in ("plague", "soldier", "dead_behind", "biter", "dead_left", "dead_right", "limper", "tie", "player_bound", "dagger", "map"):
    text = re.sub(rf'\[ext_resource [^\n]*id="{old}"\]\n', "", text)
text = text.rstrip("\n") + "\n\n" + write()
for key, kind, path in [("mapscene", "Script", "res://scripts/world/scenes/OverrunScene.cs"), ("step", "Script", "res://scripts/world/scenes/SceneStep.cs"),
                        ("move", "Script", "res://scripts/world/scenes/SceneMove.cs"), ("held", "Script", "res://scripts/world/scenes/HeldThing.cs"),
                        ("hit_fx", "PackedScene", "res://scenes/fx/spells/hd/feat-hit-bludgeoning.tscn"), ("pack_mesh", "ArrayMesh", "res://assets/models/scenery/story/player_pack.res"),
                        ("player_pack", "PackedScene", "res://scenes/world/landmarks/player_pack.tscn")] + [(k, "Resource", v) for k, v in ART.items()]:
    line = f'[ext_resource type="{kind}" path="{path}" id="{key}"]'
    old = re.search(rf'\[ext_resource [^\n]*id="{key}"\]', text)
    text = text.replace(old.group(0), line) if old else text.replace("\n[sub_resource", f"\n{line}\n[sub_resource", 1).replace(f"\n\n{line}", f"\n{line}\n", 1)
text = re.sub(r'\[sub_resource [^\n]*id="dagger_shine"\]\n(?:[^\n]+\n)*\n?', "", text)
people = ", ".join(f'NodePath("{p[0]}")' for p in PEOPLE)
text = re.sub(r'NodePath\("DeadWest"\)[^\]]*\]', f'NodePath("DeadWest"), {people}]', text, count=1)
if '"Scenes"' not in text.split("[node name", 2)[1]:
    text = text.replace('"Stands", "Trees")]', '"Stands", "Scenes", "Trees")]', 1).replace('\nTrees = [', '\nScenes = [NodePath("Rescue")]\nTrees = [', 1)
with open(PATH, "w", encoding="utf-8", newline="\n") as f:
    f.write(text)

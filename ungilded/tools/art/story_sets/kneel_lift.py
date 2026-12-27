"""Writes assets/sprites/npcs/kneel_lift/frames.tres: the Guard takes hold of the kneeling Player and pulls him to his feet, one clip `up` made of
pictures of kneel_rope, `take_kneeling` and then `haul_up`. It begins on the two single sprites and ends on `hold` 1. They are one clip because it is
the standing clip of `lifted` and so plays without a cue. Run this again after new art, then "stage.py c1_court", which reads the clip's length."""
import pathlib, re

NPCS = pathlib.Path(__file__).resolve().parents[3] / "assets/sprites/npcs"
TAKE, LIFT = "take_kneeling", "haul_up"

text = (NPCS / "kneel_rope/frames.tres").read_text(encoding="utf8")
paths = {i: p for p, i in re.findall(r'path="([^"]+)" id="([^"]+)"', text)}


def clip(name):
    """The pictures of a clip with their seconds."""
    m = re.search(r'"frames": \[((?:(?!"frames").)*?)\],\s*"loop": \w+,\s*"name": &?"%s",\s*"speed": ([\d.]+)' % name, text, re.S)
    return list(zip([paths[i] for i in re.findall(r'ExtResource\("([^"]+)"\)', m[1])], [float(d) / float(m[2]) for d in re.findall(r'"duration": ([\d.]+)', m[1])]))


both = clip(TAKE) + clip(LIFT)
ids = {p: f"p{n}" for n, p in enumerate(dict.fromkeys(p for p, _ in both), 1)}
out = '[gd_resource type="SpriteFrames" format=3]\n\n; Written by tools/art/story_sets/kneel_lift.py from the pictures of kneel_rope.\n\n'
out += "".join(f'[ext_resource type="Texture2D" path="{p}" id="{i}"]\n' for p, i in ids.items())
out += "\n[resource]\nanimations = [{\n\"frames\": [" + ", ".join(f'{{\n"duration": {s * 10:.2f},\n"texture": ExtResource("{ids[p]}")\n}}' for p, s in both)
out += '],\n"loop": false,\n"name": &"up",\n"speed": 10.0\n}]\n'
(NPCS / "kneel_lift/frames.tres").write_text(out, encoding="utf8", newline="\n")
print(len(both), "pictures,", round(sum(s for _, s in both), 2), "s")

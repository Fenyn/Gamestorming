"""Move the settings of a field scene from its FieldSegment root to the component that exports each one.
Run once per scene that was written before the split: python tools/world/move_field_settings.py scenes/world/field.tscn ...
A scene that already has its components is left as it is. The script stops if a value has no owner, or would be lost."""
import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SEGMENT = "res://scripts/world/FieldSegment.cs"
# The export on the root, the name of its node, and the node's type. Party and Roamers are nodes the scenes had already.
COMPONENTS = [
    ("Party", "Party", None), ("Dressing", "Dressing", "Node"), ("Roamers", "Roamers", None), ("People", "People", "Node3D"),
    ("Water", "Water", "Node"), ("Gates", "Gates", "Node"), ("Cutaway", "Cutaway", "Node"), ("Overhead", "Overhead", "Node"),
    ("Rooms", "RoomViews", "Node"), ("Interactions", "Interactions", "Node"), ("Cue", "Cue", "Node3D"), ("Actors", "Actors", "Node"),
    ("Scenes", "Scenes", "Node3D"), ("Framing", "Framing", "Node3D"), ("Talk", "Talk", "Node"),
]
EXPORT = re.compile(r"\[Export(?:\([^\]]*\))?\]\s*(?:public |private |new )+[\w.?\[\]<>, ]+?\s(\w+)\s*(?:\{|=|;)")


def exports_of(pattern):
    return {name for path in ROOT.glob(pattern) for name in EXPORT.findall(path.read_text(encoding="utf-8"))}


def split_values(body):
    """The (name, text) pairs of a section's body. A value may run over several lines."""
    values, lines, depth, quoted = [], [], 0, False
    for line in body.splitlines():
        if depth == 0 and not quoted:
            start = re.match(r"(\w+) = ", line)
            if not start:
                assert not line.strip(), "not a value: " + line
                continue
            lines = []
            values.append((start.group(1), lines))
        lines.append(line)
        skip = False
        for c in line:
            if skip:
                skip = False
            elif c == "\\" and quoted:
                skip = True
            elif c == '"':
                quoted = not quoted
            elif not quoted:
                depth += (c in "([{") - (c in ")]}")
    return [(name, "\n".join(text)) for name, text in values]


def every_value(sections):
    return Counter(v for s in sections if s.startswith("[node") for v in split_values(s.split("\n", 1)[1]) if v[0] != "script")


def move(path, owners):
    sections = re.split(r"(?m)^(?=\[)", path.read_text(encoding="utf-8"))
    segment = next(re.search(r' id="([^"]+)"', s).group(1) for s in sections if s.startswith("[ext_resource") and SEGMENT in s)
    at = next(i for i, s in enumerate(sections) if s.startswith("[node"))
    if "node_paths=" in sections[at].split("\n", 1)[0]:
        return print(path, "has its components")
    before = every_value(sections)
    header, body = sections[at].split("\n", 1)
    kept, moved = [], {name: [] for name, _, _ in COMPONENTS}
    for name, text in split_values(body):
        owner = "" if name == "script" else owners[name]
        (moved[owner] if owner else kept).append(text)
    assert any(f'ExtResource("{segment}")' in v for v in kept), "the root is not a FieldSegment"
    paths = ", ".join(f'"{name}"' for name, _, _ in COMPONENTS)
    links = [f'{name} = NodePath("{node}")' for name, node, _ in COMPONENTS]
    sections[at] = "\n".join([header[:-1] + f" node_paths=PackedStringArray({paths})]", *kept, *links]) + "\n\n"
    fresh = []
    for name, node, kind in COMPONENTS:
        script = f'script = ExtResource("field_{name.lower()}")'
        if kind:
            fresh.append("\n".join([f'[node name="{node}" type="{kind}" parent="."]', script, *moved[name]]) + "\n\n")
            continue
        old = next(i for i, s in enumerate(sections) if s.startswith(f'[node name="{node}" type="Node3D" parent="."'))
        sections[old] = "\n".join([sections[old].rstrip("\n"), script, *moved[name]]) + "\n\n"
    packs = next(i for i, s in enumerate(sections) if s.startswith('[node name="Packs"'))
    sections[packs + 1:packs + 1] = fresh
    last = max(i for i, s in enumerate(sections) if s.startswith("[ext_resource"))
    scripts = [f'[ext_resource type="Script" path="res://scripts/world/field/Field{n}.cs" id="field_{n.lower()}"]\n' for n, _, _ in COMPONENTS]
    tail = sections[last][len(sections[last].rstrip("\n")):]
    sections[last] = sections[last].rstrip("\n") + "\n"
    scripts[-1] = scripts[-1].rstrip("\n") + tail
    sections[last + 1:last + 1] = scripts
    after = every_value(sections)
    after.subtract(Counter((name, link) for (name, _, _), link in zip(COMPONENTS, links)))
    assert +after == before and not -after, "values were lost"
    ids = re.findall(r'(?m)^\[ext_resource .* id="([^"]+)"', "".join(sections))
    assert len(ids) == len(set(ids)), "an id is used twice"
    path.write_text("".join(sections), encoding="utf-8", newline="\n")
    print(path, sum(before.values()), "values,", sum(map(len, moved.values())), "moved")


def main():
    owners = {name: "" for name in exports_of("scripts/world/FieldSegment*.cs")}
    for component, _, _ in COMPONENTS:
        # FieldRooms.cs and FieldRooms.Views.cs, but not a class whose name only starts the same.
        for name in exports_of(f"scripts/world/field/Field{component}.cs") | exports_of(f"scripts/world/field/Field{component}.*.cs"):
            assert name not in owners or not owners[name], f"{name} has two owners"
            owners[name] = component
    for scene in sys.argv[1:]:
        move(Path(scene), owners)


if __name__ == "__main__":
    main()

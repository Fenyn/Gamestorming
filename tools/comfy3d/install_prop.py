"""Put a finished prop into a Godot 4.6 project, with one ShaderMaterial per material name.

    python install_prop.py <build dir>/bellows.glb --mats <mats dir> --project <godot project>
        [--dest assets/props/bellows] [--set oak.wear=0.5 --set brass.wear_color=#ffe9a8]

Copies the GLB, the UV2 mask, the tileable maps it uses and prop_surface.gdshader, writes the .tres
materials, and presets the GLB's .import so Godot uses them. It overwrites its own earlier files
in --dest and touches nothing else. Open the project, or run Godot with --import, afterwards.
"""

import argparse
import json
import shutil
import struct
import sys
from pathlib import Path

HERE = Path(__file__).parent


def material_names(glb):
    data = glb.read_bytes()
    n = struct.unpack_from("<I", data, 12)[0]
    return [m["name"] for m in json.loads(data[20:20 + n]).get("materials", [])]


def literal(v):
    if v.startswith("#"):
        r, g, b = (int(v[i:i + 2], 16) / 255 for i in (1, 3, 5))
        return f"Color({r:.4f}, {g:.4f}, {b:.4f}, 1)"
    return str(float(v))


def texture_import(data, normal):
    """Import settings for a 3D texture: VRAM compressed, with mipmaps."""
    return ('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n'
            f"compress/mode=2\ncompress/high_quality=true\ncompress/normal_map={1 if normal else 2}\n"
            "mipmaps/generate=true\ndetect_3d/compress_to=0\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("glb", type=Path)
    ap.add_argument("--mats", type=Path, required=True)
    ap.add_argument("--project", type=Path, required=True)
    ap.add_argument("--dest", help="folder inside the project, default assets/props/<name>")
    ap.add_argument("--set", action="append", default=[], metavar="MAT.PARAM=VALUE")
    a = ap.parse_args()
    if not (a.project / "project.godot").exists():
        sys.exit(f"{a.project} is not a Godot project")
    name = a.glb.stem
    rel = (a.dest or f"assets/props/{name}").strip("/")
    dest = a.project / rel
    dest.mkdir(parents=True, exist_ok=True)

    tuned = {}
    for s in a.set:
        key, _, value = s.partition("=")
        mat, _, param = key.partition(".")
        tuned.setdefault(mat, {})[param] = value
    names = material_names(a.glb)
    unknown = set(tuned) - set(names)
    if unknown:
        sys.exit(f"--set names {sorted(unknown)}, but the GLB has {names}")

    def put(src, normal=False):
        if not src.exists():
            sys.exit(f"missing {src}")
        shutil.copyfile(src, dest / src.name)
        imp = dest / (src.name + ".import")
        if not imp.exists():
            imp.write_text(texture_import(src, normal))

    put(a.glb.with_name(f"{name}_mask.png"))
    shutil.copyfile(HERE / "godot" / "prop_surface.gdshader", dest / "prop_surface.gdshader")
    subs = {}
    for m in names:
        for kind in ("albedo", "normal", "orm"):
            put(a.mats / f"{m}_{kind}.png", kind == "normal")
        res = [("Shader", "prop_surface.gdshader"), ("Texture2D", f"{m}_albedo.png"), ("Texture2D", f"{m}_normal.png"),
               ("Texture2D", f"{m}_orm.png"), ("Texture2D", f"{name}_mask.png")]
        lines = [f"[gd_resource type=\"ShaderMaterial\" load_steps={len(res) + 1} format=3]", ""]
        lines += [f'[ext_resource type="{t}" path="res://{rel}/{f}" id="{i}"]' for i, (t, f) in enumerate(res, 1)]
        lines += ["", "[resource]", 'shader = ExtResource("1")']
        lines += [f'shader_parameter/{p}_tex = ExtResource("{i}")' for i, p in enumerate(("albedo", "normal", "orm", "mask"), 2)]
        lines += [f"shader_parameter/{k} = {literal(v)}" for k, v in tuned.get(m, {}).items()]
        (dest / f"{m}.tres").write_text("\n".join(lines) + "\n")
        subs[m] = {"use_external/enabled": True, "use_external/path": f"res://{rel}/{m}.tres"}

    shutil.copyfile(a.glb, dest / a.glb.name)
    (dest / (a.glb.name + ".import")).write_text(
        '[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n[params]\n\n'
        "meshes/ensure_tangents=true\nmeshes/generate_lods=true\nmeshes/create_shadow_meshes=true\n"
        "meshes/light_baking=0\nanimation/import=false\n"
        f"_subresources={json.dumps({'materials': subs})}\n")
    if (a.mats / "SOURCES.md").exists():
        shutil.copyfile(a.mats / "SOURCES.md", dest / "SOURCES.md")
    print(f"installed res://{rel}/{a.glb.name} with materials {names}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

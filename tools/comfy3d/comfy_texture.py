"""Texture a game mesh in ComfyUI from TRELLIS.2's voxel colours, then restore game scale.

    python tools/comfy3d/comfy_texture.py ref.png game_dir --source trellis.glb --out out_dir [--seed 42] [--tex 2048] [--keep-uvs]

game_dir is a blender_retopo.py output folder (<stem>_trellis_space.glb + transform.json).
The TRELLIS graph is rebuilt with the same image and seed so ComfyUI reuses its cached
stages; the game mesh is loaded beside it, unwrapped with UnwrapMesh, and baked with
BakeTextureFromVoxel (colour straight from the voxels, no ray casting through holes).
Blender then rescales it and bakes the normal map from the TRELLIS GLB (game_space.py).
"""

import argparse
import json
import subprocess
import sys
from pathlib import Path

import comfy_client as cc
import trellis2

BLENDER = r"C:\Program Files\Blender Foundation\Blender 5.0\blender.exe"
HERE = Path(__file__).parent


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("image", type=Path, help="the image the TRELLIS mesh was made from")
    ap.add_argument("game_dir", type=Path)
    ap.add_argument("--source", type=Path, required=True, help="the TRELLIS GLB, for the normal-map bake")
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--tex", type=int, default=2048)
    ap.add_argument("--remesh", type=int, default=768)
    ap.add_argument("--upsample", type=int, default=1536)
    ap.add_argument("--keep-uvs", action="store_true", help="bake onto Blender's UVs instead of UnwrapMesh")
    ap.add_argument("--server", default=cc.DEFAULT_SERVER)
    a = ap.parse_args()

    ts = next(a.game_dir.glob("*_trellis_space.glb"))
    stem = ts.name.replace("_trellis_space.glb", "")
    a.out.mkdir(parents=True, exist_ok=True)

    name = cc.upload(a.server, a.image, "trellis")
    mesh_name = cc.upload(a.server, ts, "3d")
    p = trellis2.build_prompt(name, a.seed, 200000, a.tex, a.remesh, a.upsample, False, "unused", False)
    # Keep the TRELLIS stages only. RemeshMesh (26) ran out of VRAM on a hard-surface
    # prop; the raw decoded mesh (22) is a good enough high-poly for the bakes.
    for k in [k for k in p if int(k) >= 26]:
        del p[k]
    uv_src = ["41", 0] if a.keep_uvs else ["42", 0]
    p.update({
        "40": {"class_type": "Load3DAdvanced", "inputs": {"model_file": mesh_name, "viewport_state": {}, "width": 512, "height": 512}},
        "41": {"class_type": "Get3DComponents", "inputs": {"model_3d": ["40", 0]}},
        # Colour only. BakeNormalMapFromMesh and RemeshMesh both ran out of VRAM on a
        # hard-surface prop; Blender bakes the normal map in game_space.py instead.
        "43": {"class_type": "BakeTextureFromVoxel", "inputs": {
            "mesh": uv_src, "voxel_colors": ["25", 0], "texture_size": a.tex}},
        "46": {"class_type": "ApplyTextureToMesh", "inputs": {
            "mesh": uv_src, "base_color": ["43", 0], "metallic": ["43", 1], "roughness": ["43", 2]}},
        "47": {"class_type": "SaveGLB", "inputs": {"mesh": ["46", 0], "filename_prefix": f"3d/game/{stem}"}},
    })
    if not a.keep_uvs:
        p["42"] = {"class_type": "UnwrapMesh", "inputs": {
            "mesh": ["41", 0], "segmenter": "pec", "resolution": a.tex, "padding": 2, "weld_distance": 0.0002}}
    hist = cc.run(a.server, p)
    if hist is None:
        return 1
    files = cc.output_files(hist, {"47"})
    if not files:
        print("no GLB in outputs", file=sys.stderr)
        return 2
    baked = cc.download(a.server, files[0], a.out)
    final = a.out / f"{stem}_game.glb"
    r = subprocess.run([BLENDER, "-b", "--factory-startup", "--python", str(HERE / "game_space.py"), "--",
                        str(baked), str(a.game_dir / "transform.json"), str(final), str(a.source), str(a.tex)],
                       capture_output=True, text=True)
    print("\n".join(l for l in r.stdout.splitlines() if l.startswith(("GAMESPACE", "Error", "Traceback"))))
    return r.returncode


if __name__ == "__main__":
    sys.exit(main())

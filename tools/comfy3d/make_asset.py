"""One asset, end to end: reference -> TRELLIS.2 -> game mesh -> texture -> gates -> (rig).

    python tools/comfy3d/make_asset.py --name customer_a --prompt "..." --kind humanoid --height 1.65 --out work/
    python tools/comfy3d/make_asset.py --name axe --image axe.png --kind prop --height 0.9 --faces 4000 --out work/

Every stage writes into <out>/<name>/ and the run stops at the first stage that fails.
summary.json lists each stage's artifacts and the gate results. Humanoid references
should already show an A or T pose (make_ref prompts can ask for it; repose.py fixes
an existing image with --repose).
"""

import argparse
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).parent
BLENDER = r"C:\Program Files\Blender Foundation\Blender 5.0\blender.exe"
PY = sys.executable


def newest(folder, pattern):
    """Latest file matching pattern; a re-run leaves older outputs beside the new one."""
    files = sorted(Path(folder).glob(pattern), key=lambda p: p.stat().st_mtime)
    return files[-1] if files else None


def run(cmd, log):
    print(">", " ".join(str(c) for c in cmd[:6]), "...", flush=True)
    r = subprocess.run([str(c) for c in cmd], capture_output=True, text=True, cwd=HERE)
    log.write_text(r.stdout + "\n--- stderr ---\n" + r.stderr)
    keep = ("queued", "finished", "saved", "SOURCE", "WATERTIGHT", "RETOPO", "UV ", "GATE", "RIG", "WEIGHTS",
            "POSE", "GAMESPACE", "FRONT", "Traceback", "Error", "error")
    for line in r.stdout.splitlines():
        if line.startswith(keep):
            print("  ", line)
    if r.returncode != 0:
        print("  stderr:", r.stderr[-800:])
    return r.returncode == 0


def blender(script, *args, log):
    return run([BLENDER, "-b", "--factory-startup", "--python", HERE / script, "--", *args], log)


def gates(source, game, tris, out, log):
    blender("gates.py", source, game, out, "--tris", tris, log=log)
    return json.loads(Path(out).read_text()) if Path(out).exists() else {"all_pass": False}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--name", required=True)
    ap.add_argument("--out", type=Path, required=True)
    src = ap.add_mutually_exclusive_group(required=True)
    src.add_argument("--prompt", help="text for make_ref.py")
    src.add_argument("--image", type=Path)
    ap.add_argument("--kind", choices=["humanoid", "prop"], required=True)
    ap.add_argument("--height", type=float, required=True, help="metres")
    ap.add_argument("--faces", type=int, default=None, help="triangle budget (default 15000 humanoid, 8000 prop)")
    ap.add_argument("--tex", type=int, default=None, help="texture size (default 2048 humanoid, 1024 prop)")
    ap.add_argument("--repose", choices=["T", "A"], help="repose the reference first (humanoids)")
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--remesh", type=int, default=None,
                    help="TRELLIS RemeshMesh resolution (default 768 humanoid, 512 prop: 768 ran out of VRAM on a hard-surface prop)")
    a = ap.parse_args()
    faces = a.faces or (15000 if a.kind == "humanoid" else 8000)
    tex = a.tex or (2048 if a.kind == "humanoid" else 1024)
    remesh = a.remesh or (768 if a.kind == "humanoid" else 512)
    d = a.out / a.name
    d.mkdir(parents=True, exist_ok=True)
    logs = d / "logs"
    logs.mkdir(exist_ok=True)
    summary = {"name": a.name, "kind": a.kind, "height": a.height, "faces": faces, "tex": tex, "stages": {}}

    def done(stage, ok, **info):
        summary["stages"][stage] = {"ok": ok, **{k: str(v) for k, v in info.items()}}
        (d / "summary.json").write_text(json.dumps(summary, indent=1))
        if not ok:
            print(f"STOP at {stage}")
            sys.exit(1)

    # 1. Reference
    if a.prompt:
        ok = run([PY, "make_ref.py", a.prompt, "--name", a.name, "--out", d / "ref", "--count", "1", "--seed", a.seed],
                 logs / "1_ref.txt")
        ref = newest(d / "ref", "*.png")
        done("reference", ok and ref is not None, image=ref)
    else:
        ref = a.image
        done("reference", ref.exists(), image=ref)
    if a.repose:
        ok = run([PY, "repose.py", ref, "--pose", a.repose, "--count", "1", "--out", d / "repose"], logs / "1b_repose.txt")
        ref = newest(d / "repose", "*.png")
        done("repose", ok and ref is not None, image=ref)

    # 2. TRELLIS.2
    # trellis2.py --hard (sdf remesh) is not used: on the espresso machine it left 48,726
    # open edges because TRELLIS output has inconsistent winding.
    ok = run([PY, "trellis2.py", ref, "--out", d / "trellis", "--seed", a.seed, "--remesh", remesh],
             logs / "2_trellis.txt")
    source = newest(d / "trellis", "*.glb")
    done("trellis", ok and source is not None, glb=source)

    # 3. Game mesh (Blender) and its Blender bake. Props chart UVs on the mesh itself
    #    at 80 degrees: on the espresso machine that left the fewest specks (0.073%,
    #    against 0.14% with the smoothed copy that suits organic shapes).
    uv = ["--uv-smooth", 0, "--uv-angle", 80] if a.kind == "prop" else []
    ok = blender("blender_retopo.py", source, d / "game", "--height", a.height, "--faces", faces, "--tex", tex, *uv,
                 log=logs / "3_game.txt")
    blender_glb = newest(d / "game", "*_retopo.glb")
    done("game_mesh", ok and blender_glb is not None, glb=blender_glb)

    # 4. Gates on the Blender bake (about 2 min). Only when it fails, texture in ComfyUI
    #    from the voxel colours (about 15 min): it needs no UV charting from Blender and
    #    casts no rays through holes in the TRELLIS surface.
    candidates = [("blender", blender_glb,
                   gates(source, blender_glb, faces, d / "gates_blender.json", logs / "4a_gates_blender.txt"))]
    if not candidates[0][2].get("all_pass"):
        ok = run([PY, "comfy_texture.py", ref, d / "game", "--source", source, "--out", d / "comfytex",
                  "--seed", a.seed, "--tex", tex], logs / "4b_comfytex.txt")
        comfy_glb = newest(d / "comfytex", "*_game.glb")
        if ok and comfy_glb:
            candidates.append(("comfy", comfy_glb,
                               gates(source, comfy_glb, faces, d / "gates_comfy.json", logs / "4c_gates_comfy.txt")))
    best = next((c for c in candidates if c[2].get("all_pass")), None)
    summary["gates"] = {name: g for name, _, g in candidates}
    done("gates", best is not None, chosen=best[0] if best else None, glb=best[1] if best else None)
    game = best[1]

    # 5. Rig (humanoids)
    final = game
    if a.kind == "humanoid":
        ok = blender("rig_front.py", game, d / "rig", log=logs / "6a_front.txt")
        ok = ok and run([PY, "pose2d.py", d / "rig" / "front.png", d / "rig" / "pose.json"], logs / "6b_pose.txt")
        ok = ok and blender("rig_build.py", game, d / "rig", d / "rigged", log=logs / "6c_rig.txt")
        rigged = newest(d / "rigged", "*_rigged.glb")
        done("rig", ok and rigged is not None, glb=rigged, poses=newest(d / "rigged", "*_poses.png"))
        final = rigged

    blender("inspect_glb.py", final, d / "sheet", log=logs / "7_inspect.txt")
    for tmp in d.glob("sheet_tmp_*.png"):
        tmp.unlink()
    done("final", True, glb=final, sheet=d / "sheet_sheet.png")
    print("DONE", final)


if __name__ == "__main__":
    main()

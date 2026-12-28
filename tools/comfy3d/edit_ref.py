"""Change one thing in a reference image with Qwen-Image-Edit-2509 on ComfyUI, for a concept
painting that has the right look but a part that could not work.

    python tools/comfy3d/edit_ref.py ref.png "Replace the ... Keep everything else the same." --out out_dir
"""

import argparse
import sys
from pathlib import Path

import comfy_client as cc
import repose


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("image", type=Path)
    ap.add_argument("edit", help="what to change, and what to keep")
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--count", type=int, default=1, help="a batch of 3 overflowed 24 GB and took 9 minutes a step")
    ap.add_argument("--size", type=int, default=1024)
    ap.add_argument("--slow", action="store_true", help="20 steps instead of the 4-step Lightning LoRA")
    ap.add_argument("--server", default=cc.DEFAULT_SERVER)
    a = ap.parse_args()

    a.out.mkdir(parents=True, exist_ok=True)
    name = cc.upload(a.server, a.image, "trellis")
    prefix = f"trellis_edit/{a.image.stem}_s{a.seed}"
    prompt = repose.build_prompt(name, "T", "keep", a.seed, a.count, a.size, not a.slow, prefix, "")
    prompt["8"]["inputs"]["prompt"] = a.edit
    hist = cc.run(a.server, prompt)
    if hist is None:
        return 1
    for f in cc.output_files(hist, {"13"}):
        cc.download(a.server, f, a.out)
    return 0


if __name__ == "__main__":
    sys.exit(main())

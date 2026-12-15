"""Text to a reference image with Z-Image Turbo on ComfyUI, for assets that have no concept art.

    python tools/comfy3d/make_ref.py "prompt text" --name espresso_machine --out out_dir [--count 2]

The suffix asks for what TRELLIS.2 needs: one subject, whole and centred, plain
background, even light. Humanoids still go through repose.py for the T/A-pose.
"""

import argparse
import sys
from pathlib import Path

import comfy_client as cc

# TRELLIS.2 cannot rebuild glass: a see-through bean hopper came out as a smeared shell.
SUFFIX = (" Single subject, fully in frame and centred, plain white background, "
          "soft even studio lighting, no cast shadows, no text. Opaque materials only, no glass or transparent parts.")


def build_prompt(text, seed, count, width, height, prefix):
    return {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": "z_image_turbo_bf16.safetensors", "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": "qwen_3_4b.safetensors", "type": "lumina2", "device": "default"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": "ae.safetensors"}},
        "4": {"class_type": "ModelSamplingAuraFlow", "inputs": {"model": ["1", 0], "shift": 3.0}},
        "5": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 0], "text": text + SUFFIX}},
        "6": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["5", 0]}},
        "7": {"class_type": "EmptySD3LatentImage", "inputs": {"width": width, "height": height, "batch_size": count}},
        "8": {"class_type": "KSampler", "inputs": {
            "model": ["4", 0], "seed": seed, "steps": 9, "cfg": 1.0, "sampler_name": "euler", "scheduler": "simple",
            "positive": ["5", 0], "negative": ["6", 0], "latent_image": ["7", 0], "denoise": 1.0}},
        "9": {"class_type": "VAEDecode", "inputs": {"samples": ["8", 0], "vae": ["3", 0]}},
        "10": {"class_type": "SaveImage", "inputs": {"images": ["9", 0], "filename_prefix": prefix}},
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("prompt")
    ap.add_argument("--name", required=True)
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument("--count", type=int, default=2)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--width", type=int, default=1024)
    ap.add_argument("--height", type=int, default=1024)
    ap.add_argument("--server", default=cc.DEFAULT_SERVER)
    a = ap.parse_args()

    a.out.mkdir(parents=True, exist_ok=True)
    prefix = f"trellis_refs/{a.name}_s{a.seed}"
    hist = cc.run(a.server, build_prompt(a.prompt, a.seed, a.count, a.width, a.height, prefix))
    if hist is None:
        return 1
    for f in cc.output_files(hist, {"10"}):
        cc.download(a.server, f, a.out)
    return 0


if __name__ == "__main__":
    sys.exit(main())

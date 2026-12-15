"""Repose a character reference into a T-pose or A-pose with Qwen-Image-Edit-2509 on ComfyUI.

The output feeds trellis2.py. TRELLIS.2 copies the pose it is given, so a rig-ready
mesh needs the arms clear of the body and the fingers apart in the image.

    python tools/comfy3d/repose.py ref.png --pose T --out out_dir --count 2
"""

import argparse
import sys
from pathlib import Path

import comfy_client as cc

ARMS = {
    "T": "Arms held straight out to the sides at shoulder height, palms facing down.",
    "A": "Arms held straight and angled down about 45 degrees from the shoulders, away from the body, palms facing the thighs.",
}

PROMPT = (
    "Show the same character standing in a {pose}-pose, facing the camera, full body from head to feet, "
    "centered with empty space around it. {arms} Hands empty, all five fingers on each hand spread wide "
    "apart with clear gaps between them. Legs straight, feet a shoulder width apart. {style} "
    "Plain white background, flat even lighting, no shadows, no props."
)

# Pixel art and flat drawings rebuild as stepped geometry in TRELLIS.2, so the
# default asks for a 3D render. The input image anchors style more than text does.
STYLES = {
    "render": "Turn the character into a high-detail 3D game character model render with smooth surfaces "
              "and clean shading, keeping the same outfit, colours, face and body proportions.",
    "keep": "Keep the same outfit, colours, body proportions and art style.",
}


def build_prompt(image_name, pose, style, seed, count, size, lightning, prefix, extra):
    text = PROMPT.format(pose=pose, arms=ARMS[pose], style=STYLES[style]) + (" " + extra if extra else "")
    model = ["3", 0]
    p = {
        "1": {"class_type": "LoadImage", "inputs": {"image": image_name}},
        "2": {"class_type": "ImageScaleToTotalPixels", "inputs": {
            "image": ["1", 0], "upscale_method": "lanczos", "megapixels": 1.0, "resolution_steps": 1}},
        "3": {"class_type": "UNETLoader", "inputs": {"unet_name": "Qwen-Image-Edit-2509_fp8_e4m3fn.safetensors", "weight_dtype": "default"}},
        "4": {"class_type": "CLIPLoader", "inputs": {"clip_name": "qwen_2.5_vl_7b_fp8_scaled.safetensors", "type": "qwen_image", "device": "default"}},
        "5": {"class_type": "VAELoader", "inputs": {"vae_name": "qwen_image_vae.safetensors"}},
    }
    if lightning:
        p["14"] = {"class_type": "LoraLoaderModelOnly", "inputs": {
            "model": ["3", 0], "lora_name": "qwen\\Qwen-Image-Lightning-4steps-V1.0.safetensors", "strength_model": 1.0}}
        model = ["14", 0]
    p.update({
        "6": {"class_type": "ModelSamplingAuraFlow", "inputs": {"model": model, "shift": 3.0}},
        "7": {"class_type": "CFGNorm", "inputs": {"model": ["6", 0], "strength": 1.0}},
        "8": {"class_type": "TextEncodeQwenImageEditPlus", "inputs": {"clip": ["4", 0], "prompt": text, "vae": ["5", 0], "image1": ["2", 0]}},
        "9": {"class_type": "TextEncodeQwenImageEditPlus", "inputs": {"clip": ["4", 0], "prompt": "", "vae": ["5", 0], "image1": ["2", 0]}},
        "10": {"class_type": "EmptySD3LatentImage", "inputs": {"width": size, "height": size, "batch_size": count}},
        "11": {"class_type": "KSampler", "inputs": {
            "model": ["7", 0], "seed": seed, "steps": 4 if lightning else 20, "cfg": 1.0 if lightning else 2.5,
            "sampler_name": "euler", "scheduler": "simple", "positive": ["8", 0], "negative": ["9", 0],
            "latent_image": ["10", 0], "denoise": 1.0}},
        "12": {"class_type": "VAEDecode", "inputs": {"samples": ["11", 0], "vae": ["5", 0]}},
        "13": {"class_type": "SaveImage", "inputs": {"images": ["12", 0], "filename_prefix": prefix}},
    })
    return p


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("image", type=Path)
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument("--pose", choices=["T", "A"], default="T")
    ap.add_argument("--style", choices=list(STYLES), default="render")
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--count", type=int, default=2, help="candidates in one batch")
    ap.add_argument("--size", type=int, default=1024, help="square output size")
    ap.add_argument("--lightning", action="store_true", help="4-step Qwen-Image Lightning LoRA")
    ap.add_argument("--extra", default="", help="text appended to the edit prompt")
    ap.add_argument("--server", default=cc.DEFAULT_SERVER)
    a = ap.parse_args()

    a.out.mkdir(parents=True, exist_ok=True)
    name = cc.upload(a.server, a.image, "trellis")
    prefix = f"trellis_repose/{a.image.stem}_{a.pose}_{a.style}_s{a.seed}"
    hist = cc.run(a.server, build_prompt(name, a.pose, a.style, a.seed, a.count, a.size, a.lightning, prefix, a.extra))
    if hist is None:
        return 1
    for f in cc.output_files(hist, {"13"}):
        cc.download(a.server, f, a.out)
    return 0


if __name__ == "__main__":
    sys.exit(main())

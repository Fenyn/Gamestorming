"""Image to GLB through Pixal3D or TRELLIS.2 on a remote ComfyUI.

Mirrors the "Pixal3D & TRELLIS.2: Image to Model" template (ComfyUI 0.35).

    python tools/comfy3d/trellis2.py ref.png --out out_dir                     textured, TRELLIS.2
    python tools/comfy3d/trellis2.py ref.png --out out_dir --model pixal3d --raw

--raw skips the unwrap and bakes and saves vertex colours. Use it when the mesh is only a
reference for a rebuild (see the prop-rebuild skill).
"""

import argparse
import json
import sys
from pathlib import Path

import comfy_client as cc


def remesh_inputs(hard):
    """RemeshMesh settings. The template's udf mode with 20 Taubin passes rounds every
    edge. hard=True tries sdf with QEF sharp-edge recovery, but sdf needs consistent
    winding: on the espresso machine it left 48,726 open edges. Not recommended."""
    if hard:
        return {"sign_mode": "sdf", "sign_mode.qef": True, "sign_mode.manifold": False, "smooth_iters": 2}
    return {"sign_mode": "udf", "sign_mode.qef": False, "sign_mode.drop_inverted_components": False,
            "sign_mode.drop_enclosed_components": False, "smooth_iters": 20}


def build_prompt(image_name, seed, faces, tex, remesh_res, upsample_res, use_alpha, prefix, save_high, hard=False,
                 model="trellis2", raw=False):
    mask = ["1", 1] if use_alpha else ["3", 0]
    p = {
        "1": {"class_type": "LoadImage", "inputs": {"image": image_name}},
        "2": {"class_type": "LoadBackgroundRemovalModel", "inputs": {"bg_removal_name": "birefnet.safetensors"}},
        "3": {"class_type": "RemoveBackground", "inputs": {"bg_removal_model": ["2", 0], "image": ["1", 0]}},
        "4": {"class_type": "ImageCropToMask", "inputs": {
            "images": ["1", 0], "masks": mask, "width": 1024, "height": 1024,
            "pad_factor": 1.1, "grow_mask": 0, "background": "#000000"}},
        "5": {"class_type": "CLIPVisionLoader", "inputs": {"clip_name": "dino_v3_L_naf_fp32.safetensors"}},
        "6": {"class_type": "Trellis2Conditioning", "inputs": {"clip_vision_model": ["5", 0], "image": ["4", 0]}},
        "7": {"class_type": "UNETLoader", "inputs": {"unet_name": "trellis_2_int8_convrot.safetensors", "weight_dtype": "default"}},
        "8": {"class_type": "VAELoader", "inputs": {"vae_name": "trellis_2_shape_vae_bf16.safetensors"}},
        "9": {"class_type": "VAELoader", "inputs": {"vae_name": "trellis_2_texture_vae_bf16.safetensors"}},
        # Structure stage: CFG only in the last third, as in the template.
        "10": {"class_type": "CFGOverride", "inputs": {"model": ["7", 0], "cfg": 1.0, "start_percent": 0.667, "end_percent": 1.0}},
        "11": {"class_type": "RescaleCFG", "inputs": {"model": ["10", 0], "multiplier": 0.7}},
        "12": {"class_type": "ModelSamplingSD3", "inputs": {"model": ["11", 0], "shift": 5.0}},
        "13": {"class_type": "EmptyTrellis2LatentStructure", "inputs": {"batch_size": 1}},
        "14": {"class_type": "KSampler", "inputs": {
            "model": ["12", 0], "seed": seed, "steps": 12, "cfg": 7.5, "sampler_name": "euler",
            "scheduler": "normal", "positive": ["6", 0], "negative": ["6", 1], "latent_image": ["13", 0], "denoise": 1.0}},
        "15": {"class_type": "VaeDecodeStructureTrellis2", "inputs": {"samples": ["14", 0], "vae": ["8", 0], "resolution": "32"}},
        "16": {"class_type": "Trellis2ShapeStage", "inputs": {"positive": ["6", 0], "negative": ["6", 1], "voxel": ["15", 0]}},
        "17": {"class_type": "CFGOverride", "inputs": {"model": ["7", 0], "cfg": 1.0, "start_percent": 0.769, "end_percent": 1.0}},
        "18": {"class_type": "RescaleCFG", "inputs": {"model": ["17", 0], "multiplier": 0.5}},
        "19": {"class_type": "KSampler", "inputs": {
            "model": ["18", 0], "seed": seed, "steps": 20, "cfg": 7.5, "sampler_name": "euler",
            "scheduler": "normal", "positive": ["16", 0], "negative": ["16", 1], "latent_image": ["16", 2], "denoise": 1.0}},
        "20": {"class_type": "Trellis2UpsampleStage", "inputs": {
            "positive": ["16", 0], "negative": ["16", 1], "shape_latent": ["19", 0], "vae": ["8", 0],
            "target_resolution": upsample_res}},
        "21": {"class_type": "KSampler", "inputs": {
            "model": ["18", 0], "seed": seed, "steps": 12, "cfg": 7.5, "sampler_name": "euler",
            "scheduler": "simple", "positive": ["20", 0], "negative": ["20", 1], "latent_image": ["20", 2], "denoise": 1.0}},
        "22": {"class_type": "VaeDecodeShapeTrellis", "inputs": {"samples": ["21", 0], "vae": ["8", 0]}},
        "23": {"class_type": "Trellis2TextureStage", "inputs": {"positive": ["20", 0], "negative": ["20", 1], "shape_latent": ["21", 0]}},
        "24": {"class_type": "KSampler", "inputs": {
            "model": ["7", 0], "seed": seed + 1, "steps": 12, "cfg": 1.0, "sampler_name": "euler",
            "scheduler": "normal", "positive": ["23", 0], "negative": ["23", 1], "latent_image": ["23", 2], "denoise": 1.0}},
        "25": {"class_type": "VaeDecodeTextureTrellis", "inputs": {"samples": ["24", 0], "vae": ["9", 0], "shape_subdivides": ["22", 1]}},
        # Dual-contouring remesh closes the raw TRELLIS surface.
        "26": {"class_type": "RemeshMesh", "inputs": {
            "mesh": ["22", 0], "resolution": remesh_res, **remesh_inputs(hard),
            "band": 1.0, "project_back": 0.0, "fix_poles": False,
            "drop_small_components": 0.01, "precluster_max_verts": 20000000}},
        "27": {"class_type": "DecimateMesh", "inputs": {"mesh": ["26", 0], "target_face_count": faces, "placement_mode": "midpoint"}},
        "28": {"class_type": "MeshSmoothNormals", "inputs": {"mesh": ["27", 0], "crease_angle": 180.0}},
        "29": {"class_type": "UnwrapMesh", "inputs": {"mesh": ["28", 0], "segmenter": "pec", "resolution": tex, "padding": 1, "weld_distance": 0.0002}},
        "30": {"class_type": "BakeTextureFromVoxel", "inputs": {
            "mesh": ["29", 0], "voxel_colors": ["25", 0], "texture_size": tex, "reference_mesh": ["22", 0]}},
        "31": {"class_type": "BakeNormalMapFromMesh", "inputs": {
            "low_poly": ["29", 0], "high_poly": ["26", 0], "resolution": tex, "cage_distance": 0.05, "ignore_backfaces": True}},
        "32": {"class_type": "BakeAmbientOcclusion", "inputs": {
            "low_poly": ["29", 0], "high_poly": ["26", 0], "resolution": 1024, "samples": 64,
            "max_distance": 0.71, "strength": 1.0, "bias": 0.01}},
        "33": {"class_type": "ApplyTextureToMesh", "inputs": {
            "mesh": ["29", 0], "base_color": ["30", 0], "metallic": ["30", 1], "roughness": ["30", 2],
            "occlusion": ["32", 0], "normal_map": ["31", 0]}},
        "34": {"class_type": "MeshSmoothNormals", "inputs": {"mesh": ["33", 0], "crease_angle": 180.0}},
        "35": {"class_type": "SaveGLB", "inputs": {"mesh": ["34", 0], "filename_prefix": prefix}},
        "36": {"class_type": "PreviewImage", "inputs": {"images": ["4", 0]}},
    }
    if model == "pixal3d":
        # Pixal3D projects image features along the camera, so it needs the field of view.
        p["7"]["inputs"]["unet_name"] = "pixal3d_int8_convrot.safetensors"
        p["40"] = {"class_type": "LoadMoGeModel", "inputs": {"model_name": "moge_2_vitl_normal_fp16.safetensors"}}
        p["41"] = {"class_type": "MoGeInference", "inputs": {
            "moge_model": ["40", 0], "image": ["4", 0], "resolution_level": 9, "fov_x_degrees": 0.0,
            "batch_size": 4, "force_projection": True, "apply_mask": True}}
        p["42"] = {"class_type": "MoGeGeometryToFOV", "inputs": {"moge_geometry": ["41", 0], "axis": "horizontal", "unit": "degrees"}}
        p["6"] = {"class_type": "Pixal3DConditioning", "inputs": {
            "clip_vision_model": ["5", 0], "image": ["4", 0], "camera_angle_x": ["42", 0]}}
    if raw:
        for k in ("29", "30", "31", "32", "33"):
            del p[k]
        p["34"] = {"class_type": "PaintMesh", "inputs": {"mesh": ["28", 0], "voxel_colors": ["25", 0]}}
    if save_high:
        p["37"] = {"class_type": "SaveGLB", "inputs": {"mesh": ["26", 0], "filename_prefix": prefix + "_high"}}
    return p


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("image", type=Path)
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument("--server", default=cc.DEFAULT_SERVER)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--faces", type=int, default=200000, help="decimation target")
    ap.add_argument("--tex", type=int, default=2048, help="UV atlas and bake size")
    ap.add_argument("--remesh", type=int, default=768, help="RemeshMesh voxel resolution")
    ap.add_argument("--upsample", type=int, default=1536, help="TRELLIS.2 shape resolution (1024-2048)")
    ap.add_argument("--use-alpha", action="store_true", help="use the image's alpha instead of BiRefNet")
    ap.add_argument("--save-high", action="store_true", help="also save the undecimated remeshed mesh")
    ap.add_argument("--hard", action="store_true", help="hard-surface remesh: sharp edges, light smoothing")
    ap.add_argument("--model", choices=["trellis2", "pixal3d"], default="trellis2")
    ap.add_argument("--raw", action="store_true", help="vertex colours only, no unwrap or bakes")
    ap.add_argument("--timeout", type=int, default=1800)
    a = ap.parse_args()

    a.out.mkdir(parents=True, exist_ok=True)
    name = cc.upload(a.server, a.image, "trellis")
    prefix = f"3d/{a.model}/{a.image.stem}_s{a.seed}"
    prompt = build_prompt(name, a.seed, a.faces, a.tex, a.remesh, a.upsample, a.use_alpha, prefix, a.save_high, a.hard, a.model, a.raw)
    (a.out / f"{a.image.stem}_{a.model}_s{a.seed}.prompt.json").write_text(json.dumps(prompt, indent=1))
    hist = cc.run(a.server, prompt, a.timeout)
    if hist is None:
        return 1
    for f in cc.output_files(hist, {"35", "37"}):
        cc.download(a.server, f, a.out)
    return 0


if __name__ == "__main__":
    sys.exit(main())

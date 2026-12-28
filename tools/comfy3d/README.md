# comfy3d

Scripts that turn one reference image, or a text prompt, into a game mesh for Godot 4.6. Generation runs on the ComfyUI PC on the LAN. Mesh work, baking and rigging run in Blender 5.0 on this PC.

## Setup

ComfyUI runs under Pinokio on 192.168.4.40. Pinokio shares it on the LAN on a port from 42000 up that changes between restarts, so `comfy_client.py` looks for it. Set `COMFY3D_SERVER` to a full URL to skip the search. Port 8188 on that PC answers with a Node error and is not ComfyUI.

The ComfyUI PC needs ComfyUI 0.34 or later (native TRELLIS.2 nodes), the TRELLIS.2 int8 model with its two VAEs, `dino_v3_L_naf_fp32` and `birefnet` for TRELLIS.2, Qwen-Image-Edit-2509 with `qwen_2.5_vl_7b_fp8_scaled` and `qwen_image_vae` for reposing, Z-Image Turbo with `qwen_3_4b` and `ae` for text to image, and comfyui_controlnet_aux for DWPose. Blender is `C:\Program Files\Blender Foundation\Blender 5.0\blender.exe`.

## Props seen up close

`make_asset.py` below remeshes the generated model, which suits characters and background props. For an object the player handles or stands beside, use the `prop-rebuild` skill (`.claude/skills/prop-rebuild/`). It keeps the generated model as a reference only and rebuilds the prop from clean parts.

| Script | What it does |
|---|---|
| `edit_ref.py` | Changes one part of a concept painting with Qwen-Image-Edit |
| `trellis2.py --model pixal3d --raw` | Raw reference model with vertex colours |
| `make_material.py` | Tileable albedo, normal and ORM maps in a chosen colour |
| `partkit.py` | Part shapes, checks, wear mask and GLB export for a Blender build script |
| `test_partkit.py` | Breaks a small prop in each way the checks should catch |
| `install_prop.py` | Puts the GLB, maps and materials into a Godot project |
| `prop_round.py` | One full round: build, install in a scratch copy, screenshots, comparison sheet |

## One command

```
python make_asset.py --name customer_b --kind humanoid --height 1.75 --out work --prompt "..."
python make_asset.py --name grinder --kind prop --height 0.3 --image grinder.png --out work
```

`make_asset.py` runs every stage below into `work/<name>/`, stops at the first stage that fails, and writes `summary.json` with each stage's files and the gate results. Humanoids default to 15,000 triangles and 2048 textures, props to 8,000 triangles and 1024 textures. A run takes 15 to 25 minutes, most of it on the ComfyUI PC.

## Stages

| Stage | Script | Runs on | Time |
|---|---|---|---|
| Reference from text | `make_ref.py` | ComfyUI, Z-Image Turbo | under 1 min |
| Repose to T or A pose | `repose.py` | ComfyUI, Qwen-Image-Edit-2509 | 5 to 11 min |
| Image to textured mesh | `trellis2.py` | ComfyUI, TRELLIS.2 | 3 to 4 min |
| Game mesh, UVs, bake | `blender_retopo.py` | Blender | about 2 min |
| Texture from voxel colours | `comfy_texture.py` | ComfyUI, then Blender | about 15 min |
| Gates | `gates.py` | Blender | under 1 min |
| Front render for joints | `rig_front.py` | Blender | seconds |
| 2D joints | `pose2d.py` | ComfyUI, DWPose | under 1 min |
| Skeleton and skin weights | `rig_build.py` | Blender | under 1 min |
| Stats and four-view sheet | `inspect_glb.py` | Blender | under 1 min |

Each script's header gives its arguments. Times are from the 4090 PC with an empty queue. Jobs that swap between Qwen and TRELLIS take longer because both models do not fit in its 32 GB of RAM at once.

## What each stage does

TRELLIS.2 copies the style and pose of its input. A pixel-art reference comes out as stepped, blocky geometry at every setting, and a crouched pose comes out crouched. `repose.py --style render` asks Qwen to redraw the character as a 3D game render in a T or A pose with spread fingers, which fixes both. Clean stylised renders, like the Green Bean references from `make_ref.py`, need no repose.

`blender_retopo.py` scales the TRELLIS mesh to the requested height with the feet on the ground, voxel-remeshes it into one closed piece, drops loose fragments, and decimates it to the triangle budget. It charts UVs with Smart UV on a smoothed copy of the mesh, relaxes the charts with Minimum Stretch, and bakes base colour (through emission, so metallic areas do not go dark) and a normal map from the TRELLIS mesh. QuadriFlow is still available with `--method quadriflow`, but at 13,000 quads it thinned arms to sticks.

Props chart UVs on the decimated mesh at an 80 degree angle limit (`--uv-smooth 0 --uv-angle 80`), and humanoids chart a smoothed copy. Props default to 8,000 triangles and a TRELLIS remesh of 512. At 6,000 triangles the round knobs were visibly faceted. At 768 the ComfyUI remesh ran out of VRAM on a hard-surface shape. `trellis2.py --hard` switches the remesh to sdf mode for sharper edges, but TRELLIS output has inconsistent winding and the espresso machine came out crumpled with 48,726 open edges, so nothing uses it.

`comfy_texture.py` is the fallback when the Blender bake fails its gates. It loads the Blender mesh into ComfyUI beside a cached copy of the same TRELLIS run, unwraps it with `UnwrapMesh`, and bakes colour straight from TRELLIS's voxel colours, so no bake ray can pass through a hole in the TRELLIS surface. `game_space.py` then moves the result back to game scale and bakes the normal map in Blender, because ComfyUI's normal bake ran out of VRAM on the espresso machine.

The rig stage renders the game mesh from the front with an orthographic camera, finds 2D joints with DWPose, and maps each joint onto the mesh at the middle of the body depth. DWPose runs without its person detector, which rejected a character whose head was a quarter of its height. `rig_build.py` builds 52 bones named after Godot's `SkeletonProfileHumanoid`, including three bones for each finger, and skins the mesh with Blender's heat weights. When heat weighting leaves more than 1% of vertices bare, it weights a voxel-remeshed copy and copies the weights across with a Data Transfer modifier. It then fills any unweighted vertex from its nearest neighbour, limits each vertex to four bones, and renders four test poses (rest, arms down, elbows and knee bent, fingers curled).

## Gates

`gates.py` compares a game mesh with its TRELLIS source and fails on any of these:

| Gate | Limit |
|---|---|
| Pieces and open edges | 1 piece, 0 open edges |
| Triangles | at most the budget |
| Distance from game surface to source surface | 95% within 0.5% of height, all within 3% |
| Front silhouette overlap with the source | IoU 0.97 or more |
| Mean colour difference in the front view | 8 / 255 or less |
| Speck pixels in the front view | 0.03% or less |
| Rig, when skinned | 0 unweighted vertices, at most 4 bones per vertex |

The speck limit comes from the Warmaiden test, where 0.076% showed as visible dark flecks on the arms. A speck is a pixel that differs by more than 60 / 255 from every source pixel within 2 px, so colour edges that moved a fraction of a pixel do not count. The distance gate measures only from the game mesh to the source, because TRELLIS keeps interior layers (a body under a jacket) that the voxel remesh fills.

## Results so far

| Asset | Triangles | Gates | Notes |
|---|---|---|---|
| Green Bean customer A (text prompt) | 15,000 | all pass | Rigged, 52 bones, imports in Godot 4.6 with the humanoid bone names |
| Green Bean customer B (text prompt, `make_asset.py`) | 15,000 | all pass | Heat weights failed on the game mesh; the voxel-proxy fallback weighted every vertex |
| Espresso machine, second prompt (`make_asset.py`) | 8,000 | all pass | Specks 0.011%, 231 UV islands, remesh 512 |
| Espresso machine, first prompt | 6,000 | fails specks | Glass bean hopper; at 8,000 triangles the specks sat only on the hopper rim |
| Warmaiden (pixel concept, reposed) | 20,000 | fails specks | The TRELLIS mesh has thousands of open edges, and bake rays fall through them |

## Known limits

- TRELLIS.2 invents the back of a model from the front view. The espresso machine's back came out as a plain panel.
- TRELLIS.2 cannot rebuild glass. Z-Image Turbo ignored "opaque materials only" and still drew a glass hopper and water tank, so check the reference before generating.
- Colours come out darker than the reference (sage green turned dark green). The texture gate compares the game mesh with the TRELLIS mesh, not with the reference image, so it does not catch this.
- DWPose needs a clear front view with the hands apart from the body. The rig stage stops if any body joint is missing.
- Heat weights crease the thigh when the leg lifts 60 degrees. There are no corrective shapes or twist bones.
- Godot prints `ERROR: Parameter "t" is null.` while importing each rigged GLB. The import still succeeds and the cause is not known.
- Animation retargeting in Godot is not tested yet.

## Upgrades not installed

These would need new models or custom nodes on the ComfyUI PC.

| Upgrade | What it would change | Licence |
|---|---|---|
| Make-It-Animatable (ComfyUI-BrainDead `BD AutoRig`) | Replaces the DWPose rig with a learned 65-bone Mixamo-style rig in under a second | MIT |
| SAM 3D Body model file | 3D joints instead of 2D joints mapped onto the mesh; the nodes are already installed | SAM Licence |
| Pixal3D multi-view with Qwen-Image-Edit-2511 and fal's Multiple-Angles LoRA | Real side and back views instead of an invented back | MIT, Apache-2.0 |
| TRELLIS.2 texture-only nodes (visualbruno ComfyUI-Trellis2) | Textures the final low-poly mesh from the reference image | check before use |

---
name: prop-rebuild
description: Make a finished 3D prop for a Godot game in this repo - concept painting, image to 3D as a reference, a clean rebuild part by part in Blender, tileable PBR materials with baked wear, and a check in the game's own lighting beside the painting. Use when asked to model, make or remake a 3D object, machine, prop or piece of furniture that players see up close, to turn a picture into a game model, to clean up an image-to-3D mesh, or to replace placeholder meshes. Not for characters or creatures (tools/comfy3d/make_asset.py rigs those), sprites, or whole levels.
---

# Prop rebuild

An image-to-3D model looks right from across the room and melted up close. So it is only used here as a guide. The prop that ships is built from separate clean parts by a script, and it gets new materials.

Scripts are in `tools/comfy3d/`. `example_bellows.py` and `example_prop.json` beside this file are the build script and settings of the trial prop, which passed every check. Read them before you write your own.

## Before you start

- Work in a folder outside the game, `G:\comfy3d_work\<name>\`. Never edit the game project until Anthony asks for the prop to go in. `prop_round.py` tests in a scratch copy.
- Find the object's size, footprint, front and moving parts in the game's own scene and scripts. The rebuild keeps them.
- Read the game's look in its design doc. Collect its approved art and 5 to 8 photos or renders of the same kind of object, as the repo CLAUDE.md asks, and write down how the object works and how its parts join.
- Run at most one Blender render at a time. `prop_round.py` takes one of the four `G:\ug_heavy_*.lock` slots by itself.

## 1. Concept painting

```
python make_ref.py "<prompt>" --name bellows --out <work>/concept --count 4
```

Z-Image Turbo, about 1 to 2 minutes for four. Ask for one object, a three-quarter view from slightly above, chunky readable shapes and the game's style. The script adds the plain background. If Anthony asks for Astra, GPT-6 Astra in Codex can paint it instead.

Look at all four and reject any that fails one of these:

1. The whole object is in frame on a plain background, with nothing cut off.
2. It could work. Lids can open, hinges are where the part turns, straps do not clamp a moving part. Image models get this wrong often: all eight bellows in the trial had folds that could not close.
3. Every part joins another part, and you can say what each one is made of.

Fix one wrong part with `edit_ref.py <image> "Replace ... Keep everything else the same." --out <dir>`, one image at a time. In the trial one edit took 25 minutes on the 4090. It kept the rest of the painting intact and gave the bag level folds, but squared off its shape. Painting four new concepts is quicker, so try that first. If the painting still gets a part wrong, keep the painting for its look, build the part the way it works, and list the change in the report.

## 2. Raw 3D model, for reference only

```
python trellis2.py <painting> --out <work>/raw --model pixal3d --raw --faces 300000
blender -b --factory-startup --python inspect_glb.py -- <work>/raw/<file>.glb <work>/raw/raw 620 -42 -28
```

The first takes 6 to 10 minutes. Run it in the background and write the materials and the first build script meanwhile. `--model trellis2` is the alternative. The second command writes `raw_sheet.png` and prints width and depth at ten heights. Its last two numbers are turn and tilt: Pixal3D poses the model to the painting's camera, so change them until the first view is a level front. Run it on your own GLB as well and compare the numbers. In the trial this showed the first rebuild was a fifth too squat, which the painting alone had hidden. Do not trust its back, its undersides or any thin part. Do not import it into the build.

## 3. Rebuild from parts

Write `build_<name>.py` with `partkit.Kit`. First list every part with its shape, material and what holds it, down to nails and collars. Then pick the call for each:

| Part | Call |
|---|---|
| Board, plate, seat | `slab` from an outline |
| Leg, block, bracket | `box`, with `taper` |
| Handle, nozzle, foot, knob | `lathe` |
| Strap, hose, pipe, wire | `sweep`, whose two ends must reach another part |
| Bag, cushion, vessel body | `loft` through rings |
| Nail, rivet, screw head | `stud` |
| Anything that moves | the same calls with `group=`, after `kit.group(name, pivot, tilt)` |

Sink joined parts 2 to 4 mm into each other. Bevel every hard edge. Give wood its `grain` axis along the length of the piece. Budget 8,000 to 12,000 triangles for something handled up close and 2,000 to 5,000 for the rest.

`kit.finish()` stops the build on a hole, an inside-out part, a floating part, a strap or hose that ends in the air, two faces in the same plane, or a budget overrun. Fix the part it names. Do not loosen the check.

## 4. Materials

```
python make_material.py oak     --source wood:painted --color "#dca66c" --out <work>/mats
python make_material.py leather --source polyhaven:brown_leather --color "#9a4d2c" --contrast 0.5 --rough 0.5 --out <work>/mats
python make_material.py brass   --source metal:cast --color "#dcab4a" --rough 0.3 --out <work>/mats
```

Use one material for each thing the object is made of. Pick each colour from the painting between its lit and shaded areas, since the game adds its own light. Poly Haven textures are CC0, and `https://api.polyhaven.com/assets?t=textures` lists them. Photo wood looked wrong beside a painted concept, which is why `wood:painted` exists. Look at each texture before you use it.

`finish()` bakes the mask for occlusion, edge wear and crevice dirt. `prop_surface.gdshader` mixes it with the materials, and the `set` list in `prop.json` tunes each one.

## 5. Check in Godot, then repeat

Write `prop.json` (the header of `prop_round.py` shows the fields) and run `python prop_round.py <work>/prop.json`. One round takes about 45 seconds and writes `sheet.png`, the painting beside the shots. Match the first view and its field of view to the painting. Include one view closer than a player can get, one of the back, and one from where the player stands.

Each round, open the sheet and the close shots at full size. List the differences from the painting, largest first: outline and proportions, then missing or wrong parts, then materials, then small detail. Fix the largest and run again. Stop when all of these hold:

- the outline and proportions match the painting, apart from changes you listed
- each material is recognisable in the close shot without its colour
- edges are round, with no visible facets at the player's distance
- no texture seam, stretch or crowded grain in any close shot
- it belongs beside the objects already in the scene

Things the trial ran into:

- Black metal means the scene has nothing to reflect. Lower `<metal>.metal` to about 0.4, or suggest a ReflectionProbe for the room.
- Grain crowds round thin turned parts unless they have a `grain` axis.
- A batch of three edits overflowed the 24 GB card and took 9 minutes a step. Cancel only your own job, by its prompt id.

## 6. Hand over

Send Anthony `sheet.png`, the triangle count, and a list of what you built differently from the painting or had to invent, such as the back. When he wants it in the game, run `install_prop.py` on the project itself, swap the meshes in the object's scene, and keep its root, its collision box and the nodes its scripts use.

## Licences

Checked 2026-12-27 at each model's own page: Pixal3D and TRELLIS.2 are MIT, Z-Image Turbo is Apache 2.0. Both 3D models also load Meta's DINOv3, which has its own licence. Some sites call Pixal3D non-commercial, but its LICENSE file is plain MIT. Its Hugging Face download is closed to the EU.

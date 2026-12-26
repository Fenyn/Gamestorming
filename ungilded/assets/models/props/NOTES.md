# Prop models

The save point (`save_statue.glb`, `save_statue.png`, a statue of Aveline) has its own script, `tools/art/build_save_point.py`: run it with Python for the texture and in Blender for the models, then import.

Low-poly replacements for the sewer sprite stamps in `assets/sprites/decor/sewer/`. Batch 1 covers the chest, ladder and ladder top. Batch 2 covers the torch bracket, brazier, pipe outlet, sluice lever and stair mouth.

## Rebuild

1. `python tools/art/draw_prop_textures.py` paints `props_atlas.png` and checks every pixel against the palette. It exits 1 on a miss or on overlapping regions.
2. `blender -b --factory-startup --python tools/art/build_props.py` builds all nine meshes and exports the glb files. It prints each model's triangle count and bounds in Godot axes.
3. From `ungilded/`, with no Godot or dotnet process running: `Godot_v4.6.2-stable_mono_win64_console.exe --headless --path . --import`.

`tools/art/prop_layout.py` holds every measurement and atlas region. Both scripts read it, so a size change is one line there.

## Files

| File | Triangles | Bounds (Godot axes, metres) |
|---|---|---|
| `chest.glb` | 98 | x -0.40..0.40, y 0..0.55, z -0.25..0.25 |
| `chest_open.glb` | 172 | x -0.40..0.40, y 0..0.86, z -0.25..0.25 |
| `ladder.glb` | 76 | x -0.30..0.30, y 0..2.20, z 0..0.37 |
| `ladder_top.glb` | 52 | x -0.30..0.30, y 0..1.10, z -0.03..0.03 |
| `torch_bracket.glb` | 88 | x -0.06..0.06, y -0.10..0.22, z -0.195..0 |
| `brazier.glb` | 116 | x -0.25..0.25, y 0..0.60, z -0.25..0.268 |
| `pipe_outlet.glb` | 94 | x -0.25..0.25, y 0..0.50, z -0.25..0 |
| `sluice_lever.glb` | 40 | x -0.255..0.10, y 0..0.54, z -0.10..0 |
| `stair_mouth.glb` | 127 | x -0.60..0.60, y -0.50..1.90, z -0.05..0.95 |
| `props_atlas.png` | | 256 x 256, shared by all nine |
| `props_atlas.tres` | | StandardMaterial3D, nearest filter, roughness 0.9 |
| `props_void.tres` | | unshaded `#1a1410`, the backs of the pipe and the stair passage |

`chest_open.glb` is the chest after looting: lid up, empty inside. It shares the closed chest's origin, outside faces and atlas regions, so the two swap on one spot. Its inside uses the atlas regions `in_wide`, `in_side` and `rim`.

All models are +Y up and centred in x.

### Batch 1

- Chest: origin at the bottom centre. The front (clasp side) faces -Z. Body 0.78 x 0.46 x 0.36. Lid 0.80 x 0.48, from 0.36 to 0.54, with 0.10 m bevels front and back. The lid overhangs the body by 1 cm on every side, so the lid line casts a shadow. Two iron bands at x = +-0.22, 0.06 wide, 2 cm proud of the body and 1 cm proud of the lid. The clasp is 0.08 x 0.17 over the lid seam.
- Ladder: rails 0.06 square, 0.60 wide overall, 2.20 tall, leaning 8 degrees back toward -Z. The origin is on the wall plane: the rails' back faces touch z = 0 at the top, and the feet stand 0.31 to 0.37 m out from the wall. Seven rungs at 0.3 m steps (y = 0.3 to 2.1), 0.05 x 0.04 in section, turned with the lean.
- Ladder top: the top 0.6 m of the ladder, standing vertical and centred on the origin in z. Rungs at y = 0.2 and 0.5, the same places as the ladder's top two rungs.

### Batch 2

The wall props use one convention. The wall face is z = 0, the front faces -Z into the room, and anything behind the wall face is +Z. The ladder is the other way round: its wall is at -Z.

- Torch bracket: back plate 0.12 x 0.20 x 0.015, centred on the origin. A 0.025 square arm runs out to a six-sided ring 0.08 across (outer) and 0.03 tall. The ring is centred at (0, 0, -0.16). A wooden shaft 0.035 square stands in the ring from y -0.10 to 0.20, and a pitch-wrapped head 0.055 square (the coals swatch) tops it from 0.13 to 0.22. The fire sprite (`torch_flame_*`, 16 x 18 px at 0.016 m per pixel) is centred 0.30 above the ring, so its lowest rows sit inside the head. The model casts no shadow (`SewerDressing.AddBracket`).
- Brazier: origin at the bottom centre. The eight-sided bowl runs from y 0.35 (radius 0.12) to the rim at 0.55 (radius 0.25), with walls 2.5 cm thick. The coals form a low mound on the inner floor at y 0.42, peaking at 0.45. The flame sprite sits at (0, 0.45, 0). Three legs 0.035 square: one at the back (+Z) and two at the front. They splay from radius 0.25 at the foot, sit 1.75 cm into the bowl wall below the rim, and stand to 0.60. A brace bar at y 0.14 joins the legs. The back leg's foot sets the bounds at z +0.268.
- Pipe outlet: origin at the wall face, bottom centre. Stone surround 0.50 square, 2 cm proud of the wall. Iron flange 0.34 across. Eight-sided pipe 0.30 across flat to flat (flat bottom), axis at y 0.25, mouth at z -0.25. The inside is dark iron, closed by a void cap 4 cm in. The pour sprite hangs from the lip at (0, 0.10, -0.25).
- Sluice lever: origin at the wall face, bottom centre. Plate 0.20 x 0.30 x 0.02. Hub at y 0.12. The bar is 0.03 square and 0.45 long. It leans 30 degrees off vertical toward -X in the wall plane, as the old sprite does. A brass knob 0.06 sits on the end. `LEVER_TILT_DEG` in `prop_layout.py` sets the angle.
- Stair mouth: origin at the wall face, bottom centre. The frame is 1.20 wide and 1.90 tall. The opening is 0.80 wide, with straight jambs to 1.30 and a six-segment round arch to 1.70. The stone facing sits 2 cm proud of the wall. Plinths, imposts and the keystone stand 3 cm further out (z -0.05). The frame reveal runs to z 0.20, so the frame is 0.25 deep. Behind it, three treads drop 0.50 in all (0.167 each, 0.25 deep) to a void quad at z 0.95. The passage walls and arch ceiling run back to the void.

## Texture

- 64 texels per metre. Batch 1 faces each map to their own region. Batch 2 faces map world-aligned onto shared swatches (iron, dark iron, brass, coals, stone, dark stone) and onto their own regions where a face carries a picture (arch facing, outlet face, bracket and lever plates, treads).
- Batch 1 density: within 4% of 64 along the long axis of every face. Across the thin faces it drifts more: rung sections are 3 texels for 4-5 cm (17% and 6% off), rails and bands 4 texels for 6 cm (4% off). Batch 2 swatch faces are exactly 64.
- Palette: wood `#5a3a1e #7a4f29 #9a6a3a #b88a52`, iron `#2b2b33 #3f4049 #5b5d69 #8a8d99`, highlight `#d9c9a0`, dark line `#1a1410`, stone `#4a4a52 #6a6a74 #8c8c96`, brass `#8a6a2a #c9a24a`, index 0 transparent. The palette check passes: 15 colours used, no pixel off the list.
- The atlas grew from 128 x 160 to 256 x 256 for batch 2. Every painted batch-1 texel is unchanged. The batch-1 glbs were rebuilt for the new UV scale; their geometry is unchanged.
- Import: `props_atlas.png.import` is lossless (`compress/mode=0`), `mipmaps/generate=false`, `detect_3d/compress_to=0`.
- The glb files embed the atlas so they open on their own in Blender. Godot ignores that copy: each `.glb.import` sets `gltf/embedded_image_handling=0` (discard), maps `props_atlas` to `props_atlas.tres` and `props_void` to `props_void.tres`, and turns LOD generation off.

## Hidden faces not built

- Batch 1: the chest bottom and body top (under the lid), the rail feet on the floor, the backs of the bands and clasp (inside the chest), and the rung ends (inside the rails).
- Batch 2: every back face on the wall, the bracket arm's ends, the bottoms of the leg feet, the pipe outlet and lever plate undersides, and the stair plinth bottoms.

Designed embeds:
- Batch 1: rung ends 5 mm into the rails. Band side walls reach 3 cm into the chest, of which 1 to 2 cm show. The clasp back sits 0.5 cm into the body and 1.5 cm into the lid.
- Batch 2: bracket arm about 4 mm into the ring wall. Brazier legs 1.75 cm into the bowl wall near the rim, and brace ends to the leg centres. Pipe 1 cm into the flange. The lever bar's start sits on the hub face.

## Review log

Review renders came from Blender 5.0.1 EEVEE: pitch 42 degrees, 18 m, vertical FOV 22, 1600 x 900, plus 3 m close shots, on a dark floor with one warm point light.

- r01: the stage had the chest's front toward the review wall. I turned the chest 180 degrees in the stage only. The model is unchanged.
- r02: at 18 m the chest reads as a chest, with the lid line, both bands and the clasp visible. The ladder's rungs separate. Two defects showed at 3 m. The rope lashings were a flat checkerboard. The clasp's two rivets and keyhole looked like a face.
- r03: lashings redrawn as diagonal wraps, two texels per turn. The clasp now has one rivet on the hasp, a seam line, and a two-texel keyhole on the lock plate. Floating-parts audit: chest 5 islands, ladder 9, ladder top 4, none floating, lowest point y = 0.
- b01 (batch 2, wall with a hole behind the stair mouth): at 18 m the arch with its voussoirs and keystone, the pipe mouth with its dark inside, the lever with its brass knob, and the brazier's bowl and coals all read. The bracket is small (0.12 x 0.20), so at 18 m it shows only as a plate with a ring. At 3 m the stair treads show through the opening and the textures stay crisp. Connectivity audit: each batch-2 model is one connected cluster.
- Godot (`scenes/dev/prop_model_spike.tscn`): 43 checks pass. Bounds match within 0.000 m, triangle counts are inside each budget, atlas surfaces use nearest filtering on an uncompressed texture with no mipmaps, and void surfaces are unshaded. Shots: `dev_shots/prop_models.png` (18 m, all eight with the Player and one `wall_torch.tscn`), `prop_models_close.png` (6 m), and `prop_bracket.png`, `prop_lever.png`, `prop_pipe.png`, `prop_brazier.png` (3 m) and `prop_stair.png` (5 m, so the 1.9 m frame fits). For each detail view the spike moves the Player and the torch beside the prop. The rings on the floor are banding in the test stage's plain floor, not the props.

- Barred gate (2026-12-24): `gate_base.glb` (118 triangles), `gate_frame.glb` (260), `gate_leaf.glb` (288) and `gate_leaf_lock.glb` (340), used by `scenes/world/barred_gate.tscn`. The `BGATE_` and `LEAF_` lines of `prop_layout.py` hold the measurements. Each leaf's origin is its hinge pin. The models hold the iron only; the masonry is `GateMasonry` boxes in the scene, drawn with the walls' material. Build with `build_props.py --only gate_base.glb,gate_frame.glb,gate_leaf.glb,gate_leaf_lock.glb`. Not in `prop_model_spike`.
- Gate bars and lock, replaced by the barred gate and no longer used (2026-12-21): `gate_bars.glb` (202 triangles, one tile wide) and `gate_lock.glb` (52). Build with `build_props.py --only gate_bars.glb,gate_lock.glb`. Not in `prop_model_spike` yet.
- Sluice board and frame (2026-12-22): `sluice_board.glb` (380 triangles) and `sluice_frame.glb` (102), one tile wide, origin at the high water's surface, used by `scenes/world/field_sluice.tscn`. Not in `prop_model_spike` yet.
- Sluice lever (2026-12-23): `sluice_lever.glb` holds two meshes, the plate with its hub and a child `Handle` whose origin is the hub. `scenes/props/sluice_lever.tscn` binds the handle, and `SluiceLever.Pull` turns only that.
- Culvert mouth and crossing grate (2026-12-24): `culvert_mouth.glb` (380 triangles) is a stone headwall three tiles wide that stands 0.65 m out from a wall, with four iron bars; `scenes/props/culvert_mouth.tscn` adds the dark behind them. `crossing_grate.glb` (528) is one tile of open iron walkway in the floor drain's square weave (bars 4.5 cm wide, about 14 cm apart) and the drain's own colours (atlas region `sw_grate_iron`), origin at the deck, the water at its X sides. Build with `build_props.py --only culvert_mouth.glb,crossing_grate.glb`. Not in `prop_model_spike`.
- The ladder top grew from 0.6 m to 1.1 m on 2026-12-22 so it stands out of half a metre of flood. The dressing draws the sluice lever at 1.8 times its built size.

## Open points

- The ladder has 76 triangles, under the brief's 100 to 200. Extra geometry would not show at 18 m, where a rung is about 6 screen pixels.
- Origins and facings for the placing code: the chest and every batch-2 wall prop face -Z, so each needs a turn to face away from its wall. The ladder's origin is on the wall face, not under its feet, and its wall is at -Z.
- The stair mouth's passage and treads lie behind the wall face (z 0 to 0.95) and below the floor (to y -0.50). A solid wall mesh will hide them unless the terrain leaves an opening behind the frame. The spike's wall has that hole. Without it, only the facing and details in front of the wall show.
- Sluice lever: I read "angled 30 degrees up" as 30 degrees off vertical, leaning sideways in the wall plane like the old sprite. If it should stick out from the wall instead, the bar direction in `build_sluice_lever` changes.

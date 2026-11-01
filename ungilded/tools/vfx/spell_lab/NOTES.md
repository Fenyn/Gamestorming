# Spell VFX lab

The user selected stock 3D for spell VFX after these tests. The lab now opens with only the stock view active. Compare enables the two experimental pixel views. Hidden views stop rendering and release their effects. Future spell assignments should reuse the pack's 3D effect families with shared playback, scale, timing and cleanup.

Compare reusable effects against Ungilded's character sprites at combat distance. The test aims to find a shared treatment that needs little work per spell. These are visual candidates, not spell assignments or finished effects.

The catalog contains 93 local EffectBlocks v4 scenes and five existing Ungilded effects. Each row uses the same source scene, scale, seed, camera and timing across three views. Stock 3D plays the source geometry. Pixel render draws the effect's meshes and particles into a transparent 256-pixel viewport and presents it on a world-space quad. Pixel + palette uses that same image with a four-color ramp. Lights and decals are mirrored into the stage, preserving their source rendering. The floor and characters retain their normal rendering in all views. The lab opens on the pack's healing rune.

The target uses `player/rest_1.png` at the shipped 0.02 metres per pixel. The effect image spans 5.12 metres, so 256 pixels gives 0.02 metres per effect pixel, 128 gives 0.04 and 64 gives 0.08. The normal camera spans 8 metres; the close camera spans 4.2 metres, both using direction (10.9, 18.4, 10.9). The floor uses the shipped sewer tile texture and the environment starts from the sewer look. Bright mode increases the ambient and key light for a second background test.

The same four colors apply to each effect family:

| Family | Shadow | Body | Light | Core |
| --- | --- | --- | --- | --- |
| Fire | `4b2935` | `b64a35` | `edaa55` | `eee5d2` |
| Ice | `253b54` | `477f9b` | `a2d2d0` | `eee5d2` |
| Green | `425a26` | `779539` | `a9bf58` | `e2e5a9` |
| Gold | `5a4539` | `a58150` | `d7bf82` | `eee5d2` |
| Arcane | `352b50` | `775a99` | `bda1d2` | `eee5d2` |

Build and run from the repository root:

```powershell
python ungilded/tools/vfx/spell_lab/import_effectblocks.py
$godotVfx = 'G:/Godot/Godot_v4.6.2-stable_mono_win64/Godot_v4.6.2-stable_mono_win64_console.exe'
& $godotVfx --headless --path ungilded --editor --import --quit
& $godotVfx --headless --path ungilded -s res://tools/vfx/spell_lab/build_spell_vfx_lab.gd
& $godotVfx --path ungilded res://scenes/dev/spell_vfx_lab.tscn
```

The build script generates the scene and its controls. The import script copies the local pack and writes `assets/fx/spell_lab/catalog.json`. Use `--source` to point at another local EffectBlocks folder. Pack paths stay under `res://PolyBlocks/EffectBlocks/` because binary materials reference that location. Demo input scripts are detached before the effect enters the tree. Particle sub-emitters remain attached and are not restarted independently. The build resaves shared binary resources to normalize their references; material settings remain unchanged. Height and palette controls allow placement and color tests without editing each asset.

For the rendered checks, append `-- --vfx-lab-test` to the scene command. Run captures off-screen with `--fixed-fps 60 --position -4000,-4000` and an absolute `--log-file` path. The test writes snapshots at 0.12, 0.4, 0.9, 1.8 and 3.35 seconds for eight samples, in the normal dark view, close dark view and normal bright view. Bright mode uses a light neutral floor as a contrast test. Effects stop after 3.2 seconds; Loop restarts them. The test also checks catalog loading, repeated playback, replacement, pause/resume, pixel resolution and cleanup. It prints `VFX LAB RESULT: PASS` when all checks pass. Headless rendering does not run these visual checks. `-- --vfx-lab-preview` saves a short preview of the default sample and exits.

`python ungilded/tools/vfx/spell_lab/make_sheets.py` combines the captures in `.godot/vfx_lab_shots`. Each sheet compares the three treatments at fixed times. The Capture button saves the current lab window separately.

## Initial comparison

The initial settings preserve the stock pack's timing and shapes. The first review checks effect visibility at combat distance, visible target silhouettes, particle density, palette and ground contact.

Round 1 passed playback and cleanup checks, but failed the effect-visibility gate. Additive materials kept RGB in the transparent viewport without writing enough alpha, making the healing rune disappear in the pixel views. The stock green flame also differed strongly from the Fire palette. The lightning sample produced small sparks at these times and did not read as a bolt.

Round 2 reconstructs coverage from the larger of alpha and RGB, unpremultiplies the sampled color, and chooses the palette step from the original brightness. The expected result is that additive runes and sparks become visible in the pixel views. Cameras, source scenes, seeds and capture times remain fixed. The round also adds shared height and palette controls and normalizes imported resource references to remove repeated UID warnings.

Round 3 preserves native lights and floor decals outside the pixel viewport, adds a light floor and captures dissipation and the empty ending. Native emitters now receive the same fixed seed as pack emitters, and pack particles run in local coordinates for shared placement and scale tests. The source scenes, camera positions and early capture times stay fixed. All 846 loading, capture and lifecycle checks pass, and the log has no runtime errors or UID warnings. Ungilded builds with zero errors, zero Ungilded warnings and 13 existing Core warnings. Rendered combat smoke passes all 16 checks.

The independent visual review finds the preserved rune readable on the light and dark floors. The existing acid splash remains readable at combat distance and is clear in its ending frames. Both are candidates for reuse. The additional pixel and palette passes offer little benefit for those examples. The fire conversion still reads as a filled oval and its orange palette clashes with the source green light. That candidate fails the recognizable-shape and restrained-core checks and needs more work. The source-rendered rune and existing pixel effects are the current starting points; this test does not establish a universal conversion or measured GPU savings.

The pixel views use a flat quad. They preserve depth testing at that plane but cannot reproduce particles wrapping around a unit or correctly intersecting every piece of geometry. Ground decals and lights keep their source colors even when the particle palette changes. Effects extending beyond the 5.12-metre image can clip. The shared scale and height controls are available for placement tests. This runtime preview tests the appearance of a possible flipbook bake; it is not a production rendering or performance recommendation. Asset-specific timing and orientation remain part of later spell assignment.

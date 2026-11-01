# Spell family coverage pass

Three specialist leads own the elemental, sacred and arcane recipes. Each lead reviews another
group's rendered images. The shared builder and runtime remain under one integration owner.
Ignition, Electric Arc and Void Warp retain the recipes from the previous study.

The catalog maps 91 spells to 21 families. This pass exercises one representative of each of
the other 18 families through the player command path. It does not establish individual visual
acceptance for every spell, target size or area variant.

## Sources

| Group | Recipes | Representatives | Round notes |
| --- | --- | --- | --- |
| Elemental | `elemental_layers.gd`, `elemental_solids.gd`, `elemental_liquids.gd`, `elemental_shapes.gd` | Frostbite, Caustic Blast, Spout, Scatter Scree, Tangle Vine, Grease | [Elemental](ELEMENTAL_NOTES.md) |
| Sacred | `sacred_layers.gd`, `sacred_shapes.gd` | Divine Lance, Heal, Shield, Guidance, Runic Weapon, Sacred Beasts | [Sacred](SACRED_NOTES.md) |
| Arcane | `arcane_layers.gd`, `arcane_shapes.gd` | Force Barrage, Slashing Gust, Haunting Hymn, Fear, Grim Tendrils, Breathe Fire | [Arcane](ARCANE_NOTES.md) |

`spell_layers.gd` selects a recipe group. `build_spell_effects.gd` generates the scenes and
checks emitter, particle and light limits. All new families have one timeline emitter, at most
one light and one animation player. These counts are not a GPU performance measurement.

## Capture

From the repository root, run:

```powershell
ungilded/tools/vfx/spells/capture_coverage_round.ps1 -Round coverage_r2 -Group elemental
ungilded/tools/vfx/spells/capture_coverage_round.ps1 -Round coverage_r2 -Group elemental -View lit
ungilded/tools/vfx/spells/capture_coverage_round.ps1 -Round coverage_r2 -Group elemental -View side
```

Groups are `elemental`, `sacred` and `arcane`. `-Spell spout` limits a capture to one member.
Add `-Wall` to place the solid occluder in front of the target and archive a `wall` subfolder.
At most two rendered captures may run together. Runs of the same group and view share an output
directory, including wall runs, and must be sequential. The helper uses the local `.godot/cleric-final-runtime` snapshot;
refresh its binaries after C# changes. Scenes, recipes and shaders are linked to the main project.

The capture saves full frames at fixed 60 fps, sampled every second frame, plus 30 fps GIFs and
fixed board crops. Normal and bright-floor crops use the same rectangle. The side view has its
own fixed rectangle. Each round archives its recipe and shader sources. Evidence lives under
`.godot/spell_vfx_shots/<round>/<group>/<view>` and is disposable local output.

Reviews use sampled frames and full-game sheets. They do not establish full-rate playback review.

Retained evidence under `.godot/spell_vfx_shots/`:

| View | Capture folder |
| --- | --- |
| Original baseline | `coverage_before/<group>/normal` |
| Normal | `coverage_r3/<group>/normal`, except Acid and Force in `coverage_r2/<group>/normal` |
| Bright floor | `coverage_final/elemental/lit`, `coverage_final/arcane/lit`, `coverage_r3/sacred/lit` |
| Side | `coverage_final/arcane/side`, `coverage_final/sacred/side`, `coverage_r3/elemental/side`; retained Acid in `coverage_final/elemental/side` |
| Electric Arc chain | `coverage_chain/chain` |
| Mental effect behind a wall | `coverage_final/arcane/normal/wall` |

## First comparison

Round 1 improved the stone eruption, healing arcs, spirit shapes, wind cuts, sound waves,
shadow volumes and flame tongues. Independent reviewers also found regressions. Spout became
sparse blue chips, Shield nearly disappeared, Runic Weapon lost its vertical glyphs, and Force
Barrage and Fear lost recognizable contact shapes. None of the first candidates reached the
unchanged 8/10 review target.

Round 2 tests wider water jets and foam, rounded asymmetric acid drops, earlier ice and vine
contact, a visible grease pool, broader shield faces, raised runes and a larger blessing star.
The arcane group tests a stronger force impact, open wind cuts, traveling sound waves, a clear
eye and pupil, narrower curling tendrils and earlier fire with eroded lower edges.

Grease exposed a transparent ordering fault. Its pool was above the ground but had priority -2,
so the priority-0 spell-zone fill covered it. Priority +1 keeps the pool visible while retaining
normal depth testing. Raising the pool farther or disabling depth testing is unnecessary.

## Later comparisons

Round 3 replaces Spout's rigid jets with two curved surfaces that dissolve, plus larger stock
foam. Its reviewer now prefers it to both the preceding candidate and the original stock
version. Vines tighten during the hold, and Grease uses unequal connected lobes. The added acid
curtains lost the comparison because their pointed edges looked like leaves; the rounded
round-2 splash is retained instead. Frost and earth were unchanged between these rounds,
confirmed by decoded RGB comparison of their motion and game sheets.

The sacred comparison prefers round 3's shield face, earlier runes and narrow lance core.
Healing and the spirit attack are unchanged. Guidance's connected star ties its earlier leaf
shape in the review. It is retained at equivalent reviewed quality because it uses two meshes
instead of four and removes four animated shader-age tracks. The small blessing and rune cues remain below the review target at game
distance. The spirit attack and shield reach 8 in the normal view; that does not establish the
same score under every background and camera.

The arcane round-2 eye and curling tendrils each reach 8 in the normal view. The eye also holds
that score from the side. The tendrils' side composition remains 7.5 because their broad area
cue overlaps the foreground caster. Force remains the weakest arcane contact. Round 3 raises
and shortens the fire surfaces to stop the terrain cutting through their lower edges.
The normal-view review prefers that fire correction and the wind sweep moved across the
recipient, scoring each 8. Force's larger core ties the preceding version and is reverted;
the slightly separated sound waves remain 7.5.

These scores are review judgments, not precise measurements. They use the same target as the
original spell study, and several families remain below it. The family notes preserve the
comparisons and the next corrections instead of marking the whole catalog visually complete.

## Known scope limits

Area cues still use the resolved footprint centroid and size. Breathe Fire and Grim Tendrils
do not yet express the cast's directional cone or line. Secondary water and earth particles
follow the body root on body-target variants, while their main geometry remains grounded.
Camera movement, raised targets and crowded production encounters need separate visual checks.
The side view exposes a square upper edge on one water surface and foam covering the waist.
Grease still has a heavy dark fill and a weak wet edge. These limits remain recorded even where
the new version wins its baseline comparison.

## Validation

The C# build has zero errors and no Ungilded warnings, with thirteen existing Core warnings.
All 104 host tests pass. The rendered combat smoke passes sixteen checks. The rank-one range
passes 126 checks across twenty-five spells, including their command execution, mapped effect
and cleanup. The rendered Electric Arc check confirms both recipients and the ordered
caster-to-first-to-second chain. Its accepted recipe files are unchanged.

All three six-family lifecycle runs pass. They check scene-local shader materials, overlapping
casts, pause/resume, cancellation before a delayed start and encounter reset. A further run
checks the retained elemental recipes after the water-surface shader and nested vine tracks
were added. The generator passes its audit for all twenty-one families. New family recipes use
6-28 particles and zero or one light per instance. Runtime GPU performance has not been profiled.

The notes pass the repository prose scan, and the new capture helpers pass their syntax checks.
Gameplay rules and the shared Core repository were not changed by this coverage pass.

Final bright-floor and side reviews found no disappearing family or lingering mesh. They retain
the size, terrain-contrast and area-composition limits above. The mental-effect wall capture
hides the eye behind the solid wall at its normal peak times; the game's separate hidden-unit
outline remains visible. The retained acid side capture shows rounded splashes on both resolved
recipients without the rejected pointed sheets.

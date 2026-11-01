# Arcane family candidates

These recipes cover the existing force, wind, sonic, mental, shadow-wave and fire-burst assignments in `SpellVfxCatalog.cs`. They share the stock secondary particles and the tested flame helper. They do not change spell rules or delivery order.

## Round 1 plan

| Family | Visible event | Main shape | Contact, spread, decay | Expected difference from baseline |
| --- | --- | --- | --- | --- |
| force | Several short magical contacts compress at the recipient. | Darts | Contacts at 0.055, 0.11 and 0.165 s; pressure expands to 0.3 s; residue ends by 0.72 s. | Three tapered inward strokes and a short outward response replace the stock sphere burst. |
| wind | Cutting air sweeps across the recipient. | Crescents | Cuts start at 0, 0.075 and 0.15 s; sweep strongest by 0.25 s; clear by 0.68 s. | Moving open cuts carry the shape, with fewer detached fragments. |
| sonic | Repeated pressure pulses cross the resolved area. | Shells | Pulses start at 0, 0.115 and 0.23 s; expand through 0.5 s; clear by 0.78 s. | Thin open shells have a dark body and visible interior gaps. |
| mental | A mind influence closes around the recipient. | Eye | Lids appear by 0.07 s, narrow from 0.22 to 0.42 s, then dissolve; clear by 0.84 s. | One closing eye replaces the repeated stock eye particles. |
| shadow-wave | Dark tendrils rise through the resolved area. | Tendrils | Starts staggered through 0.14 s; height peaks at 0.23 to 0.37 s; clear by 0.92 s. | Tapered volumes have dark interiors, narrow rims and cast-local erosion. |
| fire-burst | Flame flares across the resolved area. | Flames | Contact at 0; tongues start at 0.015, 0.07 and 0.125 s; smoke clears by 1.11 s. | Separated flame tongues replace the dense particle body and spiral curls. |

Peak light ends before the body. Small light cores use pale values; bodies carry violet, teal, pink, plum or orange, with deep versions of the same hue behind them. Dark mesh layers use alpha blending with normal scenery depth testing. Secondary sparks use additive blending; ash and smoke use alpha blending.

`arcane_shapes.gd` supplies dark-backed ribbon shading, cast-local age tracks and short floor wakes. `spell_arcane_shape.gdshader` uses no global time. Round 2 adds a separate flame shader derived from the retained flame silhouette; the accepted fire family stays unchanged.

## Integration

`arcane_layers.gd` implements `supports(family)` and `build(family)`. The returned root is `Effect`; its one `LayersAnim` player owns all animated layers and emitter starts. Ground layers are under a direct `Ground` child, reparented before any animation tracks are created.

Set `FaceCamera` for force, wind and mental. Fire tongues already face the camera in their shader; the fire-burst root can stay world-oriented. Sonic and shadow-wave use geometry with depth. Keep `SourceScale` at 1 for these generated recipes.

| Family | Timeline emitters | Particles | Lights | Latest possible particle end |
| --- | --- | --- | --- | --- |
| force | Residue | 12 | 1 | 0.72 s |
| wind | Residue | 10 | 1 | 0.68 s |
| sonic | Residue | 10 | 1 | 0.75 s |
| mental | Residue | 8 | 1 | 0.84 s |
| shadow-wave | ShadowAsh | 12 | 1 | 0.92 s |
| fire-burst | BurstEmbers, CoolingSmoke | 25 | 2 | 1.11 s |

Particle end bounds include the 0.15 s emitter window. The existing wrapper lifetimes cover these bounds. A lower quality setting can hide smoke and halve residue counts without removing the main mesh shape.

## Limits and checks

Area presentation currently places the family at the resolved area centroid and scales it to the maximum bounds. These recipes do not draw the exact cone of Breathe Fire or the exact line of Grim Tendrils. Sonic spells also share this area pulse representation. Source direction and area aspect ratio would be needed to show those footprints precisely.

The same force family also plays for Warp Step and Jump; its three contacts are a generic force cue, not a claim that every spell makes three attacks. Mental covers Fear, Charm, Sleep and other mind effects, so its eye communicates influence without depicting a particular condition. Shadow-wave also covers Bane, Malediction and Penumbral Shroud. These shared uses need separate captures before accepting a recipe for the whole family.

The root agent owns builds and captures so generated scenes and capture windows do not collide. Review results and remaining checks are recorded below. Gameplay checks include overlapping casts, pause, reset and wall occlusion.

## Round 1 observations

The generator audit passed for all 21 families without errors, as reported by the root agent. Arcane normal captures are in `.godot/spell_vfx_shots/coverage_r1/arcane/normal`; recipes are archived beside those sheets. Baseline captures are in `coverage_before/arcane/normal`.

The capture command from the repository root is:

```powershell
./ungilded/tools/vfx/spells/capture_coverage_round.ps1 -Round coverage_r1 -Group arcane -View normal
```

Sampled frames show separate flame tongues and less white coverage than the old fire body. The force contact is brief but too weak at game distance. Wind's overlapping arcs combine into a circle. Mental's pupil disappears against the target and the remaining outline reads as a ring. Shadow's thick bodies read as purple horns. Sonic retains readable expanding bands, with more internal value separation than the flat baseline bands.

These are maker observations, not acceptance scores. The original baseline and candidate preview crops differ, so comparisons of apparent scale require matching full frames or rebuilt sheets. Independent review and diagnostic views are pending.

## Round 2 changes

The root agent rebuilt the baseline previews with the same crop as round 1 before the independent review. The reviewer preferred the candidate for wind, sonic, shadow and fire, but preferred the baseline for force and mental. Their candidate scores were 4, 7, 7, 4, 7 and 7 in family-table order. All six need another round.

Changes and expected results, written before capture:

| Family | Change | Expected visible result |
| --- | --- | --- |
| force | Add two dark-edged compressed impact bodies and four staggered rays; face the camera. | A broad short contact remains visible at game distance, then clears into the existing pressure wake. |
| wind | Shorten the three arcs, vary their lengths and give them a common diagonal sweep. | Gaps remain open and the cuts cross the recipient instead of forming a circle. |
| sonic | Keep the wavefronts on one plane, remove their rotation and stagger their expansion. | Repeated expanding pressure fronts replace the nested swirl. |
| mental | Use pointed lids, enlarge the dark pupil within a violet rim and move the eye toward the camera. | A closing eye stays identifiable against the sprite through 0.3 s. |
| shadow-wave | Reduce body width from 0.22 to 0.105 and extend the curved tips. | Five separate curling tendrils replace the broad horns. |
| fire-burst | Begin the central flame at 0 s, stagger side tongues at 0.035 and 0.07 s, overlap their bases and erode the lower edge. | Fire is visible by 0.04 s and its lower silhouette has no flat horizontal cut. |

Counts, light budgets and end bounds are unchanged. The round 2 generator audit passed, and its normal captures are in `coverage_r2/arcane/normal`. Independent candidate scores were force 6, wind 7.5, sonic 7.5, mental 8, shadow-wave 8 and fire-burst 7.5. The reviewer preferred round 2 for all six families.

The root agent also reported passing lifecycle checks for all three family groups, 104 host tests and the 16 smoke checks. The lifecycle checks covered independent animated materials, overlapping casts, pause/resume, delayed-cast cancellation and reset. These are runtime checks, not visual acceptance.

## Round 3 changes

Mental and shadow-wave retain their round 2 recipes. The remaining hypotheses are:

| Family | Change | Expected visible result |
| --- | --- | --- |
| force | Increase the short compression width by 27 percent, brighten its narrow core and enlarge the three brief contacts. | Contact reads at game distance without extending its duration. |
| wind | Move cut origins 0.25 m left in camera space. | The first cut crosses the recipient instead of passing to its right. |
| sonic | Offset wavefront depth and radius, with a faster rise in the first 0.045 s. | Separate fronts remain visible as an early pressure pulse. |
| fire-burst | Raise billboard centers above their half-height and shorten their height. | The floor stops clipping each flame into a flat horizontal base. |

The fire diagnosis comes from the normal captures and presenter placement: area roots are at terrain height, while round 2 flame quads extended below terrain. Scenery depth testing remains enabled. Ground layers keep their terrain anchor.

Round 3 generator audit passed for all 21 families. Captures are in `coverage_r3/arcane/normal`. Independent review preferred the new wind and fire, both at 8. Sonic remained 7.5 with a slight visible improvement in front separation and no budget increase. Force remained 6 with no clear benefit from the wider body or stronger core, so its function was restored to round 2. Mental and shadow-wave kept their unchanged round 2 scores of 8.

## Retained recipes and open checks

| Family | Retained round | Independent normal-view score | Remaining issue |
| --- | --- | --- | --- |
| force | 2 | 6 | Compression and rays are visible, but the contact is small and its force meaning is unclear. |
| wind | 3 | 8 | The diagonal cuts cross the target; area variants still use a generic cue. |
| sonic | 3 | 7.5 | Fronts separate, but the result remains a stylized area pulse. |
| mental | 2 | 8 | The eye communicates mind influence, not a specific condition. |
| shadow-wave | 2 | 8 | Area scaling can overlap nearby units and does not preserve a line footprint. |
| fire-burst | 3 | 8 | Flame bases no longer clip at the floor; cone direction is still absent. |

These scores come from sampled normal-view sheets. They are not scores for every camera, terrain or spell assigned to the family. The original fire, electric and void study recipes are byte-identical to their pre-pass archives. The root owns the final build and lit/side diagnostic captures.

Source review found no orphan node paths in the 395 animation tracks across the six generated scenes. The two recipe files have fewer than 300 lines each. New shaders have no global `TIME` or disabled depth tests, and their animated materials are local to each cast.

## Final bright-floor diagnostic

The independent sacred reviewer inspected all 12 motion and game sheets in `coverage_final/arcane/lit`. No family lost contrast against the bright textured floor, and no stuck residue appeared in the sampled frames.

| Family | Visible result and remaining limit |
| --- | --- |
| force | Blue bodies and pale rays separate from sand, but the contact remains compact. |
| wind | Cyan cuts remain readable. |
| sonic | Dark edges preserve the gaps; late wavefronts still overlap. |
| mental | The eye remains clear. |
| shadow-wave | Strong floor contrast remains; peak stems merge and overlap the foreground ally. |
| fire-burst | Orange and yellow flames separate from tan ground; the brief peak hides part of the target. |

This diagnostic does not raise the normal-view scores or establish an 8/10 result for every family. Force remains 6 and sonic remains 7.5. Wind's thin late strokes fade into sand after the main beat.

## Final side diagnostic

The independent sacred reviewer inspected all motion and game sheets in `coverage_final/arcane/side`. No critical regression, orientation collapse or stuck residue appeared. The reviewer recommended retaining the selected recipes.

Wind's peak sits more beside and above the head than across the torso, so its normal-camera placement improvement is angle-dependent. Sonic reads as upright loops beside the party, with less clear travel direction than in the normal view. Fire keeps the fuller irregular silhouette and breakup, but its peak covers the upper target and extends toward the party. The area-centroid limitation still applies.

The mental eye keeps its identity at game distance. Shadow tendrils retain their curls and volume, with foreground-ally overlap at the peak. These findings cover sampled frames from the representative spells, not every assignment, terrain or wall arrangement.

## Force follow-up candidate 1

The retained force normal, lit and side sheets show several small floating blades and thin wakes. They lack a dominant collision. The earlier increase in compression width and core brightness did not improve the independent score.

This candidate replaces the darts, crossed spindle bodies and thin rays with three broad pressure bursts. Two short curved accents converge before contact. The bursts start at 0.025, 0.13 and 0.235 s, each expanding over 0.09 s and breaking outward over 0.29 s. Their irregular indigo perimeter surrounds a blue-violet body and a small pale core. The center clears before the outer wedges dissolve. The expected result is a repeated force impact that remains readable in the 0.083, 0.183 and 0.283 s samples.

`spell_arcane_force.gdshader` uses a cast-local age uniform. Each pressure quad has its own local material and keeps scenery depth testing. The existing camera-facing root remains required. Stock residue stays at 12 particles and one light; the later residue start moves its conservative end from 0.72 to 0.8 s. Main pressure geometry ends at 0.525 s.

Other arcane recipes and the original three study families are unchanged. Force aliases remain assigned as before, pending the root agent's semantic review. This candidate adds no source-to-target delivery links. It is awaiting generator checks and rendered independent review; the last accepted comparison score remains 6.

## Force follow-up candidate 2

Normal captures in `coverage_expand_r1/arcane/normal` show a much clearer contact at game distance. The three similar five-point bursts read as a rotating star from 0.083 through 0.283 s. The open center at 0.417 s gives a clearer release. These are maker observations; side and lit captures are still needed.

The first contact stays unchanged. The second becomes a smaller, horizontally compressed three-lobe impact, and the third becomes an oblique four-lobe impact. These two bursts have unequal lobe lengths and clear their centers earlier. Two small solid tapered fragments cross the contact plane during release, with local rotation and depth movement from 0.15 to 0.45 s. The expected result is a visible change from contact to release while preserving the first candidate's readable body.

Particle count, light count and end bounds stay unchanged. The added fragments use local materials and normal depth testing. Other family functions remain unchanged. This revision awaits rendered review.

## Force follow-up candidate 2 observations

Normal and lit sheets are in `coverage_expand_r2/arcane`. The maker prefers candidate 2 slightly over candidate 1 because its center clears earlier and the 0.283/0.417 s silhouettes repeat less. Provisional native/game scores are 7/7 for candidate 1 and 7.5/7 for candidate 2. Candidate 2 keeps those scores on the lit floor. These are maker estimates, not independent acceptance scores.

The contact is clearer than the earlier retained recipe scored at 6. Its main shape still reads as a flat star-like stamp. The small release fragments do not create a conspicuous depth cue at game distance, and the late perimeter reads as a thin outline instead of separated outward fragments. No contrast failure appears against sand.

The independent sacred reviewer preferred candidate 2 over candidate 1 and the retained coverage recipe, scoring it 7.5/7.5 native/game. The 0.083 s contact is strong, the center opens by 0.183 s and the finish is clean by 0.617 s. Lit blue edges hold and the side view remains visible. The symmetric star still reads as a flat decal in both angles. No critical regression was found; this result does not establish an 8/10 effect.

# Arcane spell variants

These candidates give each spell a different main shape and motion. They reuse stock secondary particles and the existing build helpers. They do not change rules, targets or delivery order. The existing arcane families and the original study recipes remain unchanged.

| Family ID | Event and main motion | Camera facing | Particles / lights | Conservative end |
| --- | --- | --- | --- | --- |
| force-bolt | One crisp pressure contact opens into two recoil fragments. It has one hit, unlike Force Barrage's three contacts. | Yes | 8 / 1 | 0.70 s |
| blazing-bolt | Two elongated hot strikes sweep diagonally through the recipient and shed embers. Ignition keeps its upright flame tongues. | Yes | 14 / 1 | 0.82 s |
| fireball | A rounded detonation expands from a compact center, with smaller offset lobes and a low outward pressure front. Breathe Fire keeps its separate rising plume. | No | 28 / 2 | 1.03 s |
| noise-blast | A short compression snaps into four broken outward wavefronts on a shallow oblique plane above the floor. Haunting Hymn keeps its repeated upright pulses. | No | 10 / 1 | 0.73 s |
| agonizing-despair | A dark canopy descends, followed by drooping tapered folds and falling ash. Fear keeps its closing eye. | Yes | 8 / 1 | 0.88 s |
| stupefy | Three angular crown fragments reverse unevenly, lose alignment and fall away. It has no eye or closing pupil. | Yes | 7 / 1 | 0.82 s |
| temporal | Slow's three open bands tighten, lose angular speed and hold before release. A glint also arrests its travel. | No | 8 / 1 | 0.93 s |

Use source scale 1. Suggested wrapper lifetimes are 1.1 s for Fireball and 1.0 s for the others. Fireball and Noise Blast use the resolved area centroid; the others use the recipient body anchor. Noise Blast's wave centers sit 0.8 m above the area origin. Slow's bands use the body anchor, with a separate floor anchor. Each recipe has one `Ground` child and one `LayersAnim` player. Reparenting ground geometry precedes all animation keys. Shader ages and materials belong to each cast. Normal scenery depth tests remain enabled.

`arcane_spell_layers.gd` dispatches the six spell IDs. Damage recipes live in `arcane_spell_damage.gd`; mental recipes live in `arcane_spell_mind.gd`. Slow uses `temporal_layers.gd` with family ID `temporal`.

Blazing Bolt combines its local diagonal impact with caster-to-recipient fire-ray links added by root integration. Root integration owns delivery links and resolved area placement.

Root reported a passing 37-recipe generation and 19 headless spell commands. Rendered review results and remaining limits follow below; static checks alone do not establish visual quality.

## Ranked round 1 review and round 2 hypotheses

Root reported a passing 37-recipe build and 19 headless spell commands. Normal sheets are in `coverage_ranked_r1/ranked/normal`. Maker native/game scores were Slow 7.5/7, Force Bolt 7.5/7.5, Despair 6.5/6 and Stupefy 5.5/5. Independent elemental review scored Fireball 6.5/6.5, Blazing Bolt 6.5/6.5 and Noise Blast 6/6. On the bright floor those independent scores held except Blazing Bolt's game view fell to 6 because the orange contact blended with warm terrain and targets.

| Recipe | Visible problem | Focused round 2 hypothesis |
| --- | --- | --- |
| fireball | Opaque smooth lobes conceal the whole group through 0.417 s and resemble balloons. | A shorter rounded blast, small secondary lobes and rough perforation opening by 0.18 s will expose recipients during release. Back faces are culled so holes do not reveal another opaque side of the sphere. |
| blazing-bolt | The local contact reads as a flat orange leaf with little hot interior. | A pale axial core visible from every side, with earlier eroded red taper, will make the existing elongated strike read as fire. |
| noise-blast | Thick short wave segments resemble ribbed tentacles. | Thin continuous half-fronts and one delayed echo, with smooth fading instead of striped erosion, will read as expanding pressure. |
| agonizing-despair | The upper arc resembles an umbrella; folds become clear late. | A shorter lower canopy and wider folds descending earlier will carry the silhouette through the body. |
| stupefy | Small faint crescents read as another partial ring. | Three broad angular fragments form a broken crown, reverse unevenly, then fall in sequence. |

Slow and Force Bolt retain their first candidates. Other existing families remain frozen. The new Fireball body ends by 0.43 s; its stock residue still ends by 1.03 s. Round 2 Stupefy geometry ends by 0.81 s, with residue ending by 0.82 s. Other budget limits are unchanged.

## Round 2 review and final bright floor

The arcane maker inspected all native and game sheets for Slow, Force Bolt, Despair and Stupefy in `coverage_ranked_r2/ranked/normal`, its `side` sibling, and `coverage_ranked_final/ranked/lit`. The same reviewer independently inspected Holy Light and Admonishing Ray from images only. Scores use the unchanged 8/10 strong routine spell bar and describe sampled frames.

| Spell | Normal native / game | Final bright native / game | Remaining limit |
| --- | --- | --- | --- |
| Slow | 7.5 / 7 | 7 / 6.5 | Tightening bands remain clear around the torso, but their muted amber approaches the sand color. Dark edges preserve the shape; thin strokes are less obvious at game distance. |
| Force Bolt | 7.5 / 7.5 | 7.5 / 7.5 | A clear single blue contact separates from Barrage's repeated hits. Its pressure star still looks flat. |
| Agonizing Despair | 7 / 6.5 | 7 / 6.5 | Earlier folds and a shorter canopy improve the body contact. The heavy purple drape reads more like a shell than anguish and sits partly beside the torso in the side view. |
| Stupefy | 7 / 6.5 | 7 / 6.5 | The broken crown is visible and distinct from Fear. Angular fragments overlap the health bar and briefly resemble Z marks. |
| Holy Light | 7 / 7 | 7 / 7 | A broad pale contact and gold fan remain visible on sand. The long flat bar and bent spokes feel rigid; the warm tail loses some separation. |
| Admonishing Ray | 7 / 7 | 7 / 7 | Pale contact and paired recoil arcs retain their dark edges. Direction reads mainly during the short local hit, followed by a nearly circular outline. |

The changed round 2 recipes are preferred over round 1. Slow and Force Bolt are unchanged, so their normal scores stay unchanged. All six keep their silhouettes in the side view, with no orientation collapse or stuck residue in the sampled frames. The bright diagnostic introduces no critical contrast failure. These results do not establish 8/10 for every spell.

The elemental reviewer independently preferred round 2 Fireball at 8/7.5, Blazing Bolt at 7.5/7.5 and Noise Blast at 7.5/7.5 in the normal view. Fireball opened sooner; Blazing Bolt gained a pale hot core; Noise Blast gained thin continuous pressure fronts. Side scores were 7.5 for each. Remaining limits were Fireball's pointed perimeter fragments, Blazing Bolt's rigid wedge and a small ribbed inner curl in Noise Blast.

## Fireball surface refinement and capture correction

Candidate 3 changes only vertex displacement from 0.18 to 0.065. The sphere already had 32 radial segments and 20 rings in round 2. Timing, alpha erosion and secondary lobes remain unchanged. The independent elemental reviewer preferred candidate 3 in the normal comparison at the same 8/7.5 score: the onset loses the crumpled triangular surface while perforation remains visible at 0.183 s. Rounded onset and red perimeter fragments remain limits.

Root found that large area spells could defeat the test party and interrupt later visual observations. The harness now gives party members temporary HP and checks that they survive each case. Fireball is being recaptured in `coverage_ranked_durable`; disappearance of recipients in earlier captures is not evidence of successful effect breakup. Final durable-party review remains pending. No recipe changes follow from the final bright six-spell review.

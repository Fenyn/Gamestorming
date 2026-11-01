# In-game spell effects

Use stock EffectBlocks 3D parts with generated spell shapes to show completed casts. The catalogue now has 107 spell assignments through base rank 3 and 37 generated recipes. The latest batch adds individual spell shapes and delivery paths; many older assignments still share broad families. Mapping coverage is not individual visual acceptance.

The [spell readability guide](SPELL_READABILITY.md) requires a distinct main shape and motion
for each spell. Shared families supply parts; older family mappings still need individual review.
The [executable coverage audit](IMPLEMENTED_COVERAGE_AUDIT.md) separates registered spells,
live preset identities and freeplay access.
The [individual spell pass](EXPANSION_NOTES.md) records the new recipes, runtime fixes and checks.

The [family coverage pass](COVERAGE_NOTES.md) extends the tested fire, electricity and void
approach to the other 18 families. It records specialist ownership, repeatable group captures,
independent comparisons and remaining visual limits.

## Run the range

Open `scenes/dev/spell_vfx_range.tscn` and press F6 after building Ungilded, choose Spell casting range in F9, or use PF2e casting range in the asset lab. Search the spell picker, choose a cost variant and press Cast. Repeat casts again after a three-second pause. Every cast starts a fresh level 6 encounter and chooses a caster from the spell's traditions. Targets, area origins and templates come from the combat executor's targeting queries. The range supplies dying allies, undead, water and free hands where required. The status reports the targets and any special fixture.

Force hit rolls uses 20 for spell attacks and 1 for saves; disable it for normal rolls. Temporary HP keeps the subjects available during the animation. All costs and outcomes still run through PF2e commands. Refill party and Reset encounter remain available. Legacy capture flags retain their level 1 fixtures; `--coverage=ranked` uses level 6.

Run `-- --auto-target-test` for the rendered controls and targeting checks, or add `--all-spells` for every mapped spell and cost variant. The latter also reports casts with no stock spell effect as `VFX GAP`. Camel Spit's initial grant and Grease's object variant currently resolve without stock playback; the range displays `No spell VFX emitted` for them. These are presentation gaps to address in the spell pipeline. The range does not substitute a preview effect for a command outcome.

The range grants its spell lists only to its test party. It does not change roster unlocks or normal character preparation.

## Playback

`SpellVfxCatalog` assigns families and body, ground or area placement. Heightened identities and aliases use the same assignment. `SpellVfxPlan` reads completed Core spell contexts. It excludes previews, counteracted casts, missed attacks and secondary damage entries. Healing that damages undead uses the vitality family.

`GodotPresenter3D` subscribes to the session's spell resolution channel. The same channel serves player and AI casts. Effects begin at resolution without delaying the rules. The presenter consumes matching damage and healing outcomes so the old generic spark or bandage does not play over the stock effect. Unmapped spells retain their existing presentation.

`build_spell_effects.gd` generates concrete wrapper scenes and `spell_effects.tres`. It removes demo scripts and scene inheritance, preserving stock meshes and materials. It exports emitter and draw paths so production playback needs no node discovery. `StockSpellFx` starts emission, stops loops, fades over the final 350 ms and frees itself after 1.0 to 1.8 seconds. Encounter teardown detaches the event subscription and frees all live effects.

The spell-zone bridge enters its original runtime's cleanup context when cancellation releases it. Zone removal can publish log and condition events during cleanup.

## Build and check

Import the local pack with `tools/vfx/spell_lab/import_effectblocks.py` before generating scenes. See the lab notes for provenance and local source location. Build C# first, then run Godot headless with `-s res://tools/vfx/spells/build_spell_effects.gd`.

Run the rendered range scene with `-- --spell-vfx-test` for the 17-spell baseline, or `-- --rank1-vfx-test` for 25 rank 1 casts. Both check command completion, stock playback, duplicate suppression on the same recipient and cleanup. Add `--spell=spirit-link`, for example, to run one case and log its HP outcomes and effect positions. Captures go to `.godot/spell_vfx_shots`; rank 1 captures have their own `rank1` subfolder. `SpellVfxPlanHostTests` checks mapping and outcome selection without Godot.

## Visual passes

The first captures showed undersized fire impacts and ground decorations placed at torso height for healing. The second pass increases those scales, places healing on the floor and lets continuous effects emit for longer. Bursts retain their authored particle lifetimes. Ground effects mark cast resolution only; persistent zone meshes still show lasting areas.

The initial scope covers resolution effects. Caster gestures, travelling projectiles, links between Electric Arc targets and persistent buff auras remain future work.

Independent review found the first Grease surface too large and opaque, and ward and mental cues too faint. The next pass reduces Grease to a two-tile-wide plane with low waves and dark translucent colours, increases ward gradient opacity and makes the eye cue a larger single burst. Electric Arc uses the pack's electric sparks rather than its sparse lightning emitter. Floating damage text can still hide small impacts.

Review of the revised sheets confirms readable Grease placement, visible Shield and Guidance rings, and an overhead mental-effect badge. Open visual checks: Electric Arc remains faint beside floating text; Guidance blends into green ally highlighting; the mental badge reads as a status cue without identifying Fear. These assignments remain available for in-game testing and need another art pass before final spell presentation.

`make_sheets.py <capture directory>` makes close and full-game sheets from the 0.12, 0.40 and 0.80 second captures. The scripts write captures below `.godot`; images are not source assets.

## Stronger target cues

The next pass keeps the stock layers and adds mesh accents generated by `spell_accents.gd`. Electricity has a forked bolt with a pale core. Guidance has a gold ring and star cluster; wards have a shield outline. Mental effects keep the stock eye with violet bars around it. Frost, force, divine damage, wind and water receive short shards, converging streaks, a gold lance, open arcs and a splash crown.

Each accent grows in 60 ms, holds its silhouette, then shrinks out by 500 ms for electricity or 850 ms for the other cues. Its unshadowed light fades over 250 ms. The adapter discovers the generated animation through its exported node paths. These changes do not add presentation waits to the spell command.

The added silhouettes use small Godot cylinder meshes with emission materials. No new textures, shaders or external assets are required. The pack's particle and ground layers remain reusable. Source-root scale is compensated so authored half-scale ground meshes do not shrink the added glyphs.

The expanded range adds Frostbite, Caustic Blast, Divine Lance, Void Warp, Slashing Gust, Tangle Vine, Spout and Scatter Scree. It now covers all 16 families. Captures for the first integration pass are preserved locally in `.godot/spell-vfx-before`; the first expanded pass is in `.godot/spell-vfx-round1`.

The next review found Spout too thin and Tangle Vine too similar to stone debris. Spout now emits a 32-particle foam burst above a wider splash crown. Tangle Vine uses a separate growth family with three green and brown curls around the target's ankles. Spell damage and healing numbers appear 0.65 metres higher so they leave more of the effect visible. Miss callouts and other combat numbers keep their existing placement.

Final independent review accepts the revised effects for in-game tests. Electric Arc remains visible below the raised number and fades by the 0.40-second capture. Vine curls are centered around the feet and leave the body clear. Spout stays compact and is gone by 0.80 seconds. Open art checks: Spout's angular blue shapes still resemble ice more than fluid water, and the vine curls need more organic shapes. Guidance remains a modest accent. The sampled phases show no large obscuring flash or lingering body cover.

## Validation

The build has zero errors and no Ungilded warnings. All 96 host tests pass, including equal visual-strength budgets for cantrips and rank 1 spells and an emanation starting with no affected enemies. The baseline rendered range passes 69 checks across 17 spells. The rank 1 suite passes 101 checks across 25 spells. Rendered combat smoke passes 16 checks. Spell outcome, combat events and spell coverage spikes passed the integration pass; coverage exercised 403 of 405 catalog spells with two documented skips.

The broader encounter lifecycle spike fails in an existing ownership-observer fixture. It calls the gameplay `CharacterEncounter.RuntimeOf` API after cancelling that runtime. This check does not exercise spell VFX. No Core files were changed for this pass.

## Rank 1 expansion and shared visual strength

The rank 1 pass adds 31 mappings, including Acidic Burst, Chilling Spray, Concordant Choir, Briny Bolt, runic buffs, Spirit Link and movement effects. New families cover fire bursts, sonic waves, shadow tendrils, spirit wings and runic glyphs. Haunting Hymn also uses the sonic family. Summoning, exploration spells and object placement are outside this capture batch.

Visual strength belongs to the profile and does not depend on spell rank. The shared default is 1.4 for both cantrips and rank 1 spells. It increases body-effect scale and stock light strength; area casts keep their footprint scaling. Generated mesh accents have brighter authored light pulses. The user explicitly wants frequently cast cantrips to look satisfying as well.

`spell_bursts.gd` adds expanding rings, rune shapes and short wing or tendril silhouettes. Fire bursts use the stock warm heavy-flame scene with a 350 ms emission window, 700 ms impact wave and 1.8 second cleanup. The source pack also has a blue-green fire-magic variant; the fire burst uses the warm version.

Emanations receive a caster-centered startup cue even when no enemy is affected. Healing suppression follows typed `HealingOutcome` references and their committed action. It covers ordinary healing before spell resolution and custom lasting-spell behavior afterward, such as Spirit Link's immediate transfer. Caster HP-loss feedback remains separate. Later sustained ticks retain their normal presentation.

For contact sheets, run `make_sheets.py <capture directory>` for the baseline or `make_sheets.py <rank1 capture directory> --rank1` for the rank 1 grid. Close and full-game sheets stay below 1900 pixels per side.

Independent review of the completed rank 1 captures confirms that sonic waves, tendrils, spirit wings, runic enchantments and aura footprints read at game distance. It recommends keeping their scale. Open shape checks: Breathe Fire still reads as an expanding fire burst rather than a directional cone; the tendrils look too uniform and retain electrical strands from the stock layer; Spirit Link needs a distinct connecting pulse instead of sharing Sacred Beasts' bird. Choir and Haunting Hymn share a wave shape and would benefit from different colour and rhythm. The runic flash largely clears by 0.80 seconds. These are test assignments, with those identity checks still open.

## Layered motion tests

The user found the first effects flat and asked for layered motion. The test set is Ignition, Electric Arc, Haunting Hymn, Breathe Fire, Concordant Choir and Grim Tendrils. The five shared families keep the same strength for cantrips and rank 1 spells.

The planned change replaces whole-effect scaling with independent layer timelines. Fire combines a 140 ms contact flash, staggered curled flame ribbons, stock flame particles, outward embers and slower rising smoke. Electricity combines flickering forks at different depths, two spark bursts and separate light pulses. Sonic waves rotate and travel at different times. Shadow bodies curl through depth, with narrow luminous rims and drifting ash. Stock blue electrical strands are removed from the shadow family.

| Phase | Timing | Visible job |
|---|---|---|
| Contact | 0–140 ms | Small hot core and first light pulse |
| Body | 40–400 ms | Main shape grows while secondary layers begin |
| Spread | 100–800 ms | Sparks move outward; ribbons drift and rotate |
| Dissipation | 400–1100 ms | Geometry fades independently; smoke and ash thin out |
| Clear | 1500–1950 ms | No visible residue; owned nodes have expired |

Fire uses yellow-white, orange, deep red and warm dark smoke. Electricity uses a pale core, cyan and deep blue. Sonic waves use pink-violet with dark backing ribbons. Shadow uses a dark purple body and violet rims. Each recipe has at most four emitters and two unshadowed light pulses.

`-- --layered-vfx-test --before` captures the six old effects before rebuilding scenes. `-- --layered-vfx-test` captures their layered versions afterward. The camera settles for 800 ms before each cast, particles use fixed seeds in the capture harness only, and both passes capture 0.03, 0.08, 0.16, 0.26, 0.40, 0.60, 0.85, 1.10, 1.50 and 1.95 seconds. `make_layered_sheets.py <capture directory>` makes close and full-game temporal sheets plus looping GIF previews. Normal gameplay keeps random seeds.

For repeatable comparisons after the first rebuild, generate with `-- --flat-baseline`, run the `--before` capture, then generate without that switch and capture again. The normal builder always writes layered recipes. Capture eye, look-at point and field of view are exported on the range scene; capture mode holds that pose before each draw and disables board pointer input. Interactive F6 camera controls are unchanged.

The first layered render exposed a missing `billboard_keep_scale` setting on reused particle materials. Particle meshes ignored their authored sizes and merged into a large white mass. Keeping particle scale fixed the oversized fire and electrical shards. The next comparison favored the moving layers but found sonic bands and shadow rims too thin. Their widths and early impact accents were increased. Electrical forks use narrow 3D tubes in front of the sprite and arrive at full size, followed by staggered branches and a separate residual-charge phase.

Independent comparison scores progressed from 5/10 to 7/10 for the layered candidate, compared with 4/10 for the earlier effects. The reviewer prefers its overlapping sound waves, curled shadow bodies, fire phases and clean endings. Electric Arc remains the weakest layering example. Directional breath shapes, electrical travel between targets and individual spell variations remain open art work; the shared layered test pass does not establish those shapes.

Build audits verify one timeline per layered family, no immediate automatic emitters, fixed seeds disabled in saved scenes, at most 64 particles and at most two lights. The six-cast comparison passes 25 command, duplicate-suppression and cleanup checks. The final electrical adjustment passes its focused five checks. All 96 host tests pass. Close and full-game temporal sheets and GIFs are under `.godot/spell_vfx_shots/layered` and `layered_before`.

## Sprite contact depth

Body impacts used to start on the unit's upright world axis. The visible sprite is a full camera-facing card, so its opaque texels could cut through the burst. Body spell cues now project their contact onto the current sprite plane, then move 0.25 metres times unit size toward the camera. The anchor includes altitude and unit transforms. Electric Arc's fixed world-space offset is removed. Ground and area cues retain their board placement, and all effects retain normal depth testing.

The range's `-- --occlusion-vfx-test` captures Void Warp, Ignition, Electric Arc, Heal and Spout against the same formation. Add `--spell=void-warp --wall` to place an opaque blocker in front of the target. The capture camera is fixed before casting, because its orientation determines the contact plane. The blocker hides the burst while the game's normal hidden-unit silhouette remains visible.

The build has zero errors, with 13 existing warnings in Core. All 100 host tests pass, including contact projection from three camera directions and altitude translation. The rendered five-spell suite passes 21 checks, the blocked cast passes five, and combat smoke passes 16. Local before/after captures and the comparison sheet are under `.godot/spell_vfx_shots/occlusion_before`, `occlusion` and `occlusion_compare.png`; the blocked cast is under `occlusion_wall`.

Independent visual review found no obvious torso-shaped cut in the sampled Void Warp, Ignition and Electric Arc impacts. Void Warp's strong pink light still flattens the sprite's shading. The rendered comparison covers one camera pose; rapidly rotating the camera during a burst and effects overlapping adjacent units remain open visual checks. Contacts use the camera pose at cast time.

## HD-2D study experiment

The three event goals are a visible electrical connection from caster to resolved targets, a dark void curl that contracts into a contact, and fire that stretches upward into embers. Source study: `C:/Users/Midge/.claude/skills/vfx-studio/references/hd2d_study.md`.

The baseline is saved in `.godot/spell_vfx_shots/study_before`. The first recipe pass is in `study_r1`. Electric Arc adds a generated unit-length beam with three alternating paths and short repeated pulses. Each resolved recipient gets a caster connection, without adding targets or changing damage. Ignition replaces the large stock flame mass with five tapered tongues, small stock wisps, embers and smoke. Void Warp replaces the purple splash with four dark inward curls and narrow violet edges, followed by small fragments. The fire-burst family keeps its previous recipe. The electric and void contact families also serve their existing mapped spells.

Timing targets: electrical paths pulse through 0.41 seconds and free by 0.5 seconds; target sparks end within 0.8 seconds. Fire tongues stretch and thin through roughly 0.8 seconds, with smoke ending near 1.15 seconds. Void curls contract through 0.75 seconds with a small collapse at 0.34 seconds and fragments ending near 1.05 seconds. Stock wrapper cleanup remains 1.4 to 1.6 seconds. Normal scenery depth tests stay on.

Round 1 showed the connected arc and preserved sprite color, but the main shapes were too small and thin at game zoom. Round 2 widens the flame bodies, violet edges and beam core. The expected change is visible shape at the same camera without restoring the large white fire ball or pink sprite wash.

Independent review preferred round 2 to the baseline, but found hollow fire outlines and a wire-like void cage. Round 3 replaces the fire ribbons with tapered volumes, adds a dark contracting void body and seven inward-moving fragments, and widens the electrical contact forks. Round 4 gives the fire surface color variation and erosion using the existing VFX Essential mix shader. Its two embedded 64 by 64 textures come from FastNoiseLite seed 718 in `study_layers.gd`; the generated scene carries them. UVs follow each tapered flame's circumference and height. The dissolve threshold rises independently of the shape's stretch.

The final test candidate is saved in `.godot/spell_vfx_shots/study_r4`, with `side` captures for the second angle. `make_study_sheets.py <capture directory>` writes full-game and close temporal sheets, an overview and GIF previews. Independent review prefers this candidate: electrical contact 7/10, fire and void 6/10. Fire is still rounded at its peak and needs less regular tongues and stronger detached embers. Void has more mass but still forms a regular oval from the side. These are test candidates with open art work, not final reference-quality effects. The GIFs use sparse captured phases; they are temporal previews, not full-rate recordings.

The final build has zero errors and no Ungilded warnings, with 13 existing Core warnings. All 100 host tests pass. Each rendered five-spell run passes 27 checks at the normal and alternate camera, including electrical endpoint placement and link cleanup. Combat smoke passes 16 checks before and after. The effect audit reports 48 particles and two lights for fire, 30 particles and one light for electricity, and 14 particles and one light for void. The generated link uses six meshes and no particles or lights; it is owned by the same popup layer as the impact and is freed on reset.

The library's `Links` dictionary and the profile's optional `LinkFamily` select source-to-recipient visuals. Electric Arc is the only spell assigned a link in this batch. Paths use committed recipients; rules and action timing remain unchanged. The separate link can be omitted through its library assignment. Existing `CombatScene.SpellEffects` controls the spell library. Ground-light response on bright textured terrain, rotating the camera during a burst, and stacked casts still need dedicated visual review. This range pass uses the existing flat board and two fixed views.

The final blocked Void Warp run passes six checks. Its 0.26-second capture shows the opaque wall hiding the effect while the hidden-unit outline remains visible. Captures are saved under `study_r4/wall`.

## Panel iteration

The next pass tests authored silhouettes with stock secondary particles. Acceptance is at least 8/10 for each spell from three independent reviewers covering gameplay readability, shapes and depth, and timing. The same rubric applies throughout. Reviewers see captures and the event brief, without build scripts. Their scores are opinions about the visible evidence; unresolved checks stay listed.

Event briefs: Electric Arc visibly discharges from the caster into each resolved recipient. Void Warp pulls folds and fragments inward around a visible target, then compresses. Ignition catches at the body and rises in uneven tongues that break into embers. All three must clear promptly and keep nearby units readable. Damage and action timing remain owned by the rules.

Round 5 hypothesis: replace the flame's rounded volumes with three flowing, eroding silhouettes at different positions; open the void body into tilted crescents; widen and branch the electric path. Each gets an independently grounded broken footprint. Expected evidence is upward flame motion, visible space through the void folds, and a lightning silhouette at gameplay scale. Fire peaks around 0.15 to 0.3 seconds and erodes by 0.8; void pulls inward through 0.25, compresses, and clears by 0.65; the electric path flickers through 0.3 and leaves short sparks.

Dense capture uses `--occlusion-vfx-test --study --dense` with `--fixed-fps 60`, sampling every second rendered frame. The capture clock now advances by rendered frame delta, avoiding accumulated delays between sparse screenshots. Old sparse captures remain useful for shape comparison but cannot establish exact timing against these new samples. `make_motion_preview.py` writes 30 fps GIFs and dense phase sheets; `make_study_sheets.py` retains the overview format. The test camera, encounter seed and particle seeds remain fixed. Add `--side` for the second view.

Panel scores are listed as readability / shape and depth / motion. Motion review uses sampled 30 fps frames, not video playback.

| Round | Electric Arc | Void Warp | Ignition | Main finding |
| --- | --- | --- | --- | --- |
| 5 | 7 / 7.5 / 6.5 | 7 / 7.5 / 5.5 | 7 / 7.5 / 7 | Flame silhouette improves; stretched bolt becomes a slab. |
| 6 | 8 / 7.5 / 6.5 | 7 / 7 / 6 | 7 / 7.5 / 7.5 | Bolt keeps its radial width across distances; fire erodes earlier. |
| 7 | 8 / 7.5 / 7 | 7 / 7.5 / 7 | 8 / 7.5 / 8 | Flame positions no longer line up with the camera; void needs a stronger normal view. |
| 8 | 8 / 8 / 7.5 | 7 / 8 / 8 | 8 / 7.5 / 8 | Void volume faces the camera at spawn while ground layers stay horizontal. |
| 9 | 8 / 7.5 / 7.5 | 7 / 8 / 8 | 8 / 7.5 / 8 | Broken folds and varied tips make only a small difference; scores plateau. |

Round 9 hypothesis: shorten the void's two opposing folds so they cannot close into an aura, increase the inward fragments' travel, curl and vary the flame tips, and separate the first electrical flash from dimmer residual paths. Raise spell damage popups by another 0.35 metres to clear the conduit. Expected evidence is two inward folds around an open target, less uniform fire, and a distinct electrical peak.

The user requested caster-to-first-to-second chaining during this pass. Electric Arc now uses a reusable chain topology in its profile, with 0.08 seconds between cosmetic steps. `SpellVfxPlan.Links` follows committed target selection order, including a recipient that saves for zero damage; hit cues still require an affected recipient. Counteracted casts and previews produce neither, and concealment misses do not become invented contacts. Other link profiles may use fanout. Both the link and its impact own their delayed playback and are cancelled with the encounter. The earlier fanout description above records the previous experiment.

Animated shader materials are local to each scene instance so overlapping casts keep separate clocks. `--lifecycle` checks overlapping casts, pause/resume, cancellation before a delayed start, and reset during playback. `--lit` uses the shipped forest lighting and a bright textured test floor; it is a separate diagnostic background, not a replacement for the fixed baseline camera. `capture_study_round.ps1 -Round <name>` saves a round; `-Side`, `-Chain`, and `-Lit` select additional views.

The round 9 two-target capture passes the command, both-impact, chained-endpoint and cleanup checks. Panel chain scores are 8 / 7.5 / 8. The bright-floor pass keeps electricity readable, but exposes warm-edge contrast in Ignition; readability scores there are 8 / 7 / 7 for electricity, void and fire. The unresolved checks remain part of the acceptance target.

Round 10 hypothesis: use a small screen-texture lens to pull visible space inward during Void Warp, rather than relying on the folds alone to communicate the event. The pack's `water_distortion.gdshader` provides the screen-texture approach; the new shader uses a cast-owned pulse and radial/tangential offsets. The lens retains depth testing. Test wall occlusion and overlapping casts before keeping it. Flame tips gain opposing curves and a wider dark-red edge. The electrical conduit gets a wider dark backing and a brighter first pulse. Expected evidence is visible compression, fire separation on bright ground, and a clear electrical contour.

The blind comparison of rounds 9 and 10 was a perceptual tie. One reviewer initially reported identical pixels using an RGBA difference bounding box; the zero alpha channel made that check invalid. RGB comparison confirmed 11,074 changed overview pixels, and the reviewer corrected the evidence claim. The panel still saw no reliable visual winner. The screen-texture lens was removed because it did not provide a visible benefit worth its extra pass. Its prototype remains in the round 10 recipe archive.

Round 10's two-target electrical chain received 8/10 from all three reviewers. Ignition remained below the target on bright terrain. Round 11 tested a higher lightning route and smaller moving void folds. Motion review preferred round 10 for both because the new path dominated the board and the void lost its enclosing shape. Those changes were reverted.

The readability reviewer had interpreted Void Warp as literal spatial distortion. Core's `CatalogRulesText.cs` describes a void attack on life force, not teleportation or space manipulation. Under that corrected event meaning, the reviewer changed round 10 from 7 to 8: the short dark burst reads as an attack, with peak target coverage retained as a polish concern. The other two reviewers already scored that version 8. This clarification does not change the quality bar or the underlying rules.

Round 12 keeps the tighter electrical route and the dark void folds. Fire adds three dark copies of the flame silhouettes at 1.25 times the size. Each copy shares its flame's noise, curve, age and motion, with a separate material instance and lower draw priority. Expected evidence is a dark edge against the warm floor without detached smoke or a second moving shape.

Round 12 scores for Ignition stayed at 8 / 7.5 / 8 on the normal board and 7 / 7.5 / 8 on the bright floor. The dark backing improved separation but made the peak look outlined. Round 13 tests a softer backing, a redder flame edge, and wider spacing between the tongues. Small moving ground embers replace the enclosing footprint. Expected evidence is a visible gap around the target and flame edges that separate from tan ground without a closed outline.

Round 13 Ignition scores 8 / 8 / 8 on normal and bright ground, with the same scores from the side. Reviewers prefer its separated tongues. Void Warp retains 8 / 8 / 8 across the two angles. The wider review gives the single-target electrical view 8 / 7.5 / 7.5: the side conduit looks ribbon-like, while the normal route overlaps nearby sprites and text. Earlier two-target chain scores remain recorded above. Round 14 tests a narrower first pulse and an uneven bolt cross-section to reduce the solid ribbon read. Endpoints, route and chain delay stay fixed.

Round 14 is a perceptual tie, with the same side and chain scores. RGB comparison confirms that the captures differ; an RGBA bounding-box check again gave an invalid identity claim. The uneven cross-section shader change is reverted. Round 15 tests a larger reduction: first-pulse radius 0.022, later pulses 0.014, with backing and blue-body widths reduced to 3.2 and 1.8 times the core. Expected evidence is a narrow white bolt with a visible dark edge, leaving more space beside labels and sprites.

Round 15's blind comparison used A for round 15 and B for round 13. Readability and motion preferred B's fuller discharge; shape review tied them at 8 normal and 7.5 side. Motion rated A 7.5 normal and 8 side, and B 8 in both, which differs from its earlier cross-angle judgment. These small score differences should be read as reviewer uncertainty. The thinner version is reverted. The user's request to keep cycling to the target continues this pass beyond the skill's usual fifteen rounds. Round 16 tests a modest upward bend of 0.15 local metres instead of the downward 0.25 bend. This is below round 11's rejected 0.85 rise. Expected evidence is more space between the route and intervening party sprites while retaining the fuller bolt.

Round 16 is preferred by the readability and motion reviewers. Electricity scores 8 / 8 / 8 on the normal, bright-floor and chain views, but the shape reviewer still gives the single-target side view 7.5. Its suggested correction is a thinner middle run while retaining the stronger endpoints. Round 17 tests a smooth taper to 35 percent width at the midpoint, applied to the core and both backing layers. Endpoint and branch widths remain unchanged. The capture helper now accepts `-Spell electric-arc` to capture only the changed effect.

Round 17 splits the panel: readability prefers the reduced overlap and keeps both views at 8, motion lowers the normal view to 7.5 because the route loses presence, and shape review sees no improvement. The taper is reverted. The retained version is round 16, with Ignition and Void Warp unchanged from their accepted round 13 recipes. All three receive 8 from each reviewer in the main view; the shape review of single-target Electric Arc from the side remains 7.5. This diagnostic concern is open, so the result is not an unconditional pass across every view.

| Retained view | Electric Arc | Void Warp | Ignition |
| --- | --- | --- | --- |
| Normal | 8 / 8 / 8 | 8 / 8 / 8 | 8 / 8 / 8 |
| Side | 8 / 7.5 / 8 | 8 / 8 / 8 | 8 / 8 / 8 |
| Two-target chain | 8 / 8 / 8 | Not applicable | Not applicable |

Final 30 fps previews, full-size frames and sampled sheets are under `.godot/spell_vfx_shots/study_r16`, including `chain`, `lit` and `side` folders. Bright-floor Ignition and Electric Arc each receive 8 from all reviewers. The void wall captures are under `study_r13/wall`. Reviewers inspected sampled frames; the GIFs are provided for playback. Rejected recipes remain in their round folders.

### Reusable approach

The main shapes now use generated meshes and small cast-owned shaders. EffectBlocks supplies secondary sparks, embers and smoke. This split permits a different silhouette and timing for each family while retaining the pack's useful particle meshes. No new art package or runtime dependency is needed.

Keep fire tongues at separate positions and give them different delays, curves and lifetimes. A soft dark backing helps on bright ground; a thick closed outline looks like a status marker. Give void a dark body with narrow luminous edges and inward motion. For electricity, keep tube width independent of endpoint distance, and make delivery topology part of the spell profile. Shared mesh helpers build these parts; the presenter only selects and places their scenes.

Ground layers need their own anchor. Rotating a whole effect toward the camera must not tilt its footprint off the floor. Preserve depth testing for solid terrain, and place body effects just in front of the billboard's surface. The large upward bolt route and screen refraction failed to improve these tests; the smaller upward bend is retained. Their archived captures remain available for comparison.

### Validation

The C# build reports zero errors and no Ungilded warnings, with 13 existing Core warnings. All 104 host tests pass, including ordered two-target delivery, a zero-damage save, preview/counteraction suppression, and separate recipients for Force Barrage and Heal. Combat smoke passes 16 checks. The rendered chain and lifecycle run passes 24 checks, including independent materials, pause/resume, cancellation before a delayed start, and encounter reset. Each normal or side study capture passes 17 checks; each two-target chain capture passes 18. The final lit wall test passes six checks. Its 0.08 and 0.26 second frames hide the void body behind the wall; the early rim above the wall and the hidden-unit outline remain visible.

The scene audit reports 18 particles and two lights for fire, 28 particles and one light for electricity, and 12 particles and one light for void. These are scene counts, not a GPU performance measurement. Reviews use fixed-camera sampled frames, including bright textured ground and a second angle. Camera movement during a cast and crowded production encounters remain outside this visual test. Peak target coverage and brief label overlap are retained as polish concerns.

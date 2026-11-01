# Sacred spell families

The six recipes replace whole stock effects with separate contact, body and residue layers. EffectBlocks `explosions/explosion_light/Sparks` supplies the small residue particles. The pack's healing, ground effect and phoenix options were inspected through the existing adapters and pack catalog; their main shapes repeat across unrelated support spells or imply a bird for Spirit Link.

`sacred_layers.gd` owns the family recipes. `sacred_shapes.gd` builds curved surfaces and strokes. `spell_sacred_surface.gdshader` uses an age value animated by the cast's own AnimationPlayer. Depth testing stays enabled. Materials are local to the scene instance. No layer uses the global shader clock.

## First candidate

These are hypotheses pending rendered capture and independent review.

| Family | Event to communicate | Dominant shape | Contact | Body | Residue ends |
| --- | --- | --- | --- | --- | --- |
| Vitality | Radiant force strikes the recipient | Spear | 0–100 ms | A short descending spear breaks into radial shards through 520 ms | 720 ms |
| Healing | Restoration rises around the recipient | Leaves | 25–150 ms | Three staggered green leaves rise through 935 ms | 810 ms |
| Ward | A protective surface forms around the recipient | Shield | 20–100 ms | Three curved blue panels hold briefly, then erode by 870 ms | 980 ms |
| Boon | A blessing settles on the recipient | Star | 25–120 ms | A gold four-point star lifts and contracts through 650 ms | 850 ms |
| Runic | An enchantment forms around the recipient | Runes | 35–170 ms | Upright cyan strokes assemble, then fade by 865 ms | 940 ms |
| Spirit | Spiritual energy surrounds the recipient | Wisps | 25–100 ms | Two pearl-blue wisps rise around an open center through 850 ms | 880 ms |

The initial peak should appear before 150 ms. White stays in narrow cores. Green, blue, gold and pearl bodies have darker edges for bright floors. The shader erodes the body before its visibility track ends. Residue stays smaller and dimmer than the main shape.

The healing, ward, boon and runic roots sit at the feet. Their body geometry contains its own height. Vitality and spirit use a body-centered root. A direct `Ground` child holds four short floor marks so the presenter can place them independently. No recipe requires `FaceCamera`; the ward panels and runes surround the target, while leaves curve through depth. The star has an extra depth axis. Second-angle captures still need to establish readability.

Every family has one timeline emitter, 9–14 particles, one light and one AnimationPlayer. All particle lifetimes end before 1.0 s. The longest mesh timeline is healing at 0.935 s. The caller may retain its existing 1.2 s cleanup. Low quality can hide the residue emitter and light while retaining the main geometry.

## Validation pending

The root agent owns builds and captures to avoid concurrent generator writes and more than two rendered windows. Required evidence is the fixed close and game views, bright terrain and a second angle, followed by overlap, pause and reset checks. Candidate shape and timing claims above are not capture results. The representative spells are Divine Lance, Heal, Shield, Guidance, Runic Weapon and Sacred Beasts. Spirit Link shares the spiritual recipient cue; this recipe creates no links, recipients or gameplay hits.

## Baseline observation

Inspected the six normal motion sheets in `.godot/spell_vfx_shots/coverage_before/sacred/normal`. Divine Lance shows two yellow puffs before a thin diagonal ray. Heal has a bright green floor glyph still visible at 1.5 s. Shield and Guidance are hard to separate from the clustered party and HP labels. Runic Weapon places small cyan strokes over the recipient's head. Sacred Beasts shows orange birds and rings that remain visible at 1.5 s.

The first candidate still needs comparison. Check low support geometry for party occlusion and the boon star for overlap with the turn diamond. Only sampled frames have been inspected so far.

## Round 2 hypothesis

Independent normal-view review rated round 1 healing and spirit at 7, vitality and boon at 5, runic at 4 and ward at 3. The reviewer found ward nearly invisible, runes reduced to a waist line, the boon star too small, and vitality orange against the orange target. Healing's body appeared late; spirit's paired curves read as blades.

Round 2 widens the shield radius from 0.61 to 0.91 m, raises its top and gives its dark interior 0.30 alpha with a wider bright border. Runes move from radius 0.43 to 0.78 m and from height 0.63 to 1.02 m; their strokes grow. The expected result is a visible shield surface and upright glyphs beside the recipient.

Vitality uses a larger pale-gold strike and a weaker pale light. The boon star grows and moves above one shoulder, away from the centered turn diamond. Healing reaches its broad silhouette earlier, with shorter layer delays. Spirit adds three tapered feathers to each wisp. These changes should preserve the open target while giving the peak enough area to read at game distance. Particle and light counts are unchanged. Rendered comparison is pending.

## Round 3 hypothesis

Independent review preferred round 2 for all six normal views. Scores were healing 7.5, ward 7.5, boon 7.5, runic 6.5, vitality 6 and spirit 8. The side-view review found no orientation collapse. It confirmed the flat yellow vitality wedge and found the raised runes easier to distinguish from the armor.

Round 3 changes four families. Vitality has three tapered volumes with a dark outer edge, a narrower gold body and a thin pale core. Ward has a brief highlight moving across each panel's interior. Runic strokes are wider and form 35 ms after their starts, with shorter delays between glyphs. Boon uses one joined four-point star with a dark backing in place of the separate leaves. Their sizes and placement stay close to round 2. Healing and spirit stay unchanged while the remaining views are checked.

Expected evidence is a narrow luminous strike, a shield surface visible inside its border, complete runes by 0.08–0.18 s, and a star with a joined center. Builds and captures remain owned by the root agent.

## Retained candidate and review

Independent round 3 review preferred the new ward, runic and vitality effects, scoring them 8, 7.5 and 7 respectively. Healing, boon and spirit tied their round 2 versions at 7.5, 7.5 and 8. The reviewer saw a readable shield face, runes above the shoulder by 0.183 s, and a pale lance core instead of a flat yellow wedge. Vitality still has a weak first sampled frame and limited size at game distance. These scores do not establish that all six families reached the target of 8.

The joined boon star stays despite the quality tie. Its body uses two mesh instances and two StandardMaterials, replacing four leaf instances and four ShaderMaterials. It also removes four animated shader-age tracks. The depth accent is unchanged. The joined center is visible in the close capture; game-distance visibility has no established improvement.

Round 2 side captures showed no orientation collapse. Independent round 3 bright-terrain review found no new failure: blue panels, cyan glyphs, green leaves and pearl wings remain readable. Gold guidance loses contrast against sand but remains visible through the main beat. The pale vitality contact remains visible at 0.083 s. The author inspected the same bright-terrain sheets for artifacts and found no critical regression. Normal round 3 evidence is in `.godot/spell_vfx_shots/coverage_r3/sacred/normal`; bright terrain is in the adjacent `lit` directory. Side evidence is in `coverage_r2/sacred/side`.

The retained mesh timelines end by 0.87 s; residue ends by 0.98 s. The earlier timing table records the first candidate. Source audit found no global shader time, disabled depth tests, or animation paths keyed before Ground reparenting. Functional overlap, pause, reset and final integration checks remain owned by the root agent.

## Spirit Link support cue

Spirit Link transfers life between allies. Its former `spirit` assignment reused the attacking wings of Sacred Beasts. The new `spirit-link` family communicates a bond forming around the recipient through two mint-pearl curves and four pearls moving along them. It has no strike, radial burst or wing silhouette. The plan still owns recipients; this local cue draws no connection to an invented second target.

The body-centered curves begin at 10 and 45 ms, reach their width at 80 and 115 ms, and circulate slightly upward before fading by 905 ms. Eight slow residue particles end by 890 ms. One dim light catches the start. All motion uses the cast's AnimationPlayer; no material uses global time. The first capture must establish that the curves read as circulation at game scale and remain distinct from the healing leaves and shield panels. This is an unreviewed candidate. Sacred Beasts remains on the existing `spirit` recipe.

## Individual combat spells

The user requires a distinct animation for each spell. `sacred_spell_layers.gd` adds three recipes with different timing and silhouettes. Shared helpers build their parts; the spells do not share a complete animation.

| Spell | Origin | First candidate hypothesis | Last visible layer |
| --- | --- | --- | --- |
| Holy Light | Body | A narrow horizontal gold ray catches in a pale contact, then six hot tongues curl outward. This should distinguish holy fire from Divine Lance's descending spear. | 0.80 s |
| Admonishing Ray | Body | A short precise ray stops against a small vertical contact. Two gold arcs open slightly and recoil. The arrest is an impact shape, without a lasting restraint or invented condition. | 0.70 s |
| Sudden Blight | Area, feet | Eight upright dull-green fronds collapse outward in sequence, turn brown and erode close to the ground. This should read as spreading decay, without Void Warp's inward pull. | 0.79 s |

Each candidate has one timeline emitter, one light and one animation. Residue counts are 12, 6 and 16 respectively. Ground meshes are reparented before animation paths are keyed. The new recipes use cast-owned timing and retain depth testing. Capture review must check pale-ray visibility, the distinction between the two gold impacts, and brown blight against bright terrain. These candidates have not yet been rendered or independently reviewed.

## Individual combat spells, round 2

The ranked round 1 normal captures show Spirit Link circulating around the recipient without an attack shape. Holy Light's pale contact is visible, but its ray is difficult to see. Admonishing Ray's two small gold strokes nearly disappear at game distance. Independent review scored Holy Light at 7 close and 6.5 at game distance; Admonishing Ray scored 5.5 and 5. The author found Sudden Blight's tall fronds covered several bodies after area scaling. Their bright center ridges looked like folded metal.

Round 2 lengthens and thickens Holy Light's pale ray, holding its full scale through 120 ms. Admonishing Ray has wider, taller opposed arcs and a larger short contact stroke. Both recipes now require the shared builder's camera-facing setting so their main shapes remain legible across camera angles. They retain depth testing and their existing residue. The six older sacred families and Spirit Link are unchanged.

Sudden Blight uses twelve-segment curved fronds with a maximum local height of 0.325 and width of 0.19, replacing the tall angular leaves. Its horizontal footprint and outward collapse remain. A separate matte decay shader adds a dark vein and irregular erosion without the bright ridge. The shader uses the cast's animated age. No global clock or disabled depth test is used. This candidate needs comparison against round 1 at both viewing distances and on bright terrain; author observations are not independent quality scores.

## Ranked round 2 review

Normal and side motion/game sheets are in `.godot/spell_vfx_shots/coverage_ranked_r2/ranked`. The root reviewer scored Spirit Link at 7.5 close and 7.5 at game distance, and Sudden Blight at 7 and 7. Spirit Link retains its calm mint circulation at both angles. Blight's low matte leaves collapse outward without covering torsos. The author found no angle failure in either spell.

Holy Light's longer ray is visible at both angles, but its thick gold bar at 0.083 s and angular flame spokes look rigid. A later revision could taper the ray ends and smooth the flame paths. Admonishing Ray's opposed gold arcs and brief central stroke remain visible at game distance from both angles. These are author diagnostics, not independent scores.

The sacred reviewer independently inspected the following other recipes from images only. Scores use the same target of 8 as the earlier rounds.

| Spell | Normal close / game | Side close / game | Decision and remaining limit |
| --- | --- | --- | --- |
| Blistering Invective | 7.5 / 7.5 | 7.5 / 7.5 | Keep round 2. The red hook and orange tongues are visible from 0.017 to 0.283 s, shrink by 0.417 s and clear after 0.617 s. The smooth crescent dominates the irregular flame and speech shape. |
| Splinter Volley | 6.5 / 6 | 6 / 5.5 | Keep the functioning candidate, with further revision needed for the quality target. Tan splinters blend into green and brown targets, especially from the side. A brief pale fracture edge and separated leading splinters would improve contact. |
| Bone Spray | 7 / 6.5 | 7 / 6.5 | Keep. The ivory fan reads from 0.083 to 0.183 s and falls into chips. Its pointed shards resemble feathers or knives more than bones. |
| Crashing Wave | 7.5 / 7.5 | 7.5 / 7.5 | Keep. Advancing blue crests remain visible around the bodies. Separate repeated panels per recipient and round foam dots limit the impression of one breaking wave. |

None of these sheets shows a rendering failure. The elemental reviews were sent to their recipe owner. Late party disappearance in strong area-spell captures came from lethal gameplay damage in the harness. It is not evidence of VFX cleanup. The root agent is repeating those captures with temporary HP on the party.

## Final bright-terrain review

Inspected all six assigned motion and game sheets in `.godot/spell_vfx_shots/coverage_ranked_final/ranked/lit`. None introduces a contrast failure against sand. Blistering Invective and Sudden Bolt are independent reviews; the four sacred recipes below are author artifact checks.

| Spell | Bright-terrain finding |
| --- | --- |
| Blistering Invective | Retain 7.5 close / 7.5 game. The red hook and hot tongues remain visible through 0.283 s, fade at 0.417 s and are absent at 0.850 s. The smooth crescent still dominates the flame and speech shape. |
| Sudden Bolt | Retain 7.5 / 7.5. The pale blue fork remains clear from 0.083 to 0.283 s. Its upper section overlaps the neighboring HP bar and floating temporary-HP text. The lower landing stays visible; the floor discharge fades before 0.617 s. |
| Spirit Link | Mint curves with dark edges remain visible around the recipient through 0.617 s. They fade at 0.850 s and are absent at 1.117 s. Circulation remains distinct from an attack or shield panel. |
| Sudden Blight | Green-to-brown leaves remain distinct from the sand. Erosion is visible at 0.617 s; leaves are absent at 0.850 s while the party is still visible. Later party deaths are a separate harness fault. |
| Holy Light | The pale bar and gold spokes remain visible at game distance through 0.417 s, and are absent at 0.617 s. The rigid bar and angular spoke tips remain the main shape limitation. |
| Admonishing Ray | The pale contact and opposed arcs remain legible through 0.417 s and are absent at 0.617 s. The arcs stay distinct from Holy Light's radial spokes. |

No sacred recipe changes followed this diagnostic review.

## Durable-target confirmation

The root agent added 1000 temporary HP to party members in the capture harness. Evidence is in `.godot/spell_vfx_shots/coverage_ranked_durable/ranked`. The author inspected Sudden Blight's normal and side motion sheets and both bright-terrain sheets. Leaf shape and contrast are unchanged; the leaves disappear by 0.850 s while every party member remains visible. This resolves the earlier uncertainty caused by lethal area damage.

The sacred reviewer independently compared Splinter Volley round 3 against round 2 using normal and side motion/game sheets, then inspected the round 3 bright-terrain pair. Keep round 3 at 7 close and 6.5 at game distance in all three views. Its pale cut faces remain visible against sand and both enemy colors. Separated leading splinters are clear at 0.183 s; chips disperse through 0.417 s and are absent at 0.617 s with targets intact. The remaining limit is a flat pale plank or knife silhouette with little visible depth and a small contact at game distance. The revision improves contrast but does not reach 8.

The root agent reports all 19 command cases passing 119 checks, including party survival. Builds and runtime checks were run by the root agent; this review made no runtime or recipe edits.

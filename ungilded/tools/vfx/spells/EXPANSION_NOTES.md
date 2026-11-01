# Individual spell pass

The catalogue has 107 spell assignments through base rank 3, up from 91, and 37 generated recipes. Sixteen additional spells have presentation: Blazing Bolt, Splinter Volley, Noise Blast, Fireball, Lightning Bolt, Slow, Holy Light, Admonishing Ray, Bone Spray, Agonizing Despair, Force Bolt, Sudden Bolt, Crashing Wave, Blistering Invective, Stupefy and Sudden Blight. Spirit Link replaces the attacking wings with a separate circulation effect.

Each new spell has a separate primary shape, timing or delivery path. Lightning Bolt shares Electric Arc's contact parts but uses a continuous resolved line. The [readability guide](SPELL_READABILITY.md) lists the distinctions and the older shared assignments that still need individual work.

## Runtime changes

Live Heal and Harm preparations retain host IDs, including heightened copies. `SpellVfxCatalog.Find` now resolves those IDs to their existing effects. The range uses the host preparations so these casts exercise the same identities as play. Sudden Bolt's host definition also has an assignment.

Blazing Bolt sends separate fire rays to committed recipients. Lightning Bolt uses `SpellVfxPaths` to derive a continuous line from the resolved area footprint, including empty areas and terrain clipping. It does not invent extra recipients or use nominal range beyond that footprint. Target effects remain separate and come from the completed cast outcomes.

Splinter Volley, Bone Spray and Crashing Wave orient from caster toward each recipient. `StockSpellFx.CastYaw` rotates both body geometry and the separate ground anchor. Other recipes keep their existing orientation.

## Sources and capture rounds

Specialists own `elemental_impacts.gd`, `elemental_waves.gd`, `arcane_spell_layers.gd` and its damage/mind helpers, `temporal_layers.gd`, `sacred_support.gd`, and `sacred_spell_layers.gd`. `directed_spell_layers.gd` supplies Sudden Bolt, Blistering Invective and Blazing Bolt's delivery ray. The shared dispatcher and builder generate all packed scenes.

Captures live under `.godot/spell_vfx_shots`. Each directory includes its recipe and shader inputs, native crops, full-game sheets and sampled GIFs.

| Round | Evidence |
| --- | --- |
| `coverage_expand_r1` | Refined water and Grease in normal/bright views; water side view. First revised Force Barrage normal view. |
| `coverage_expand_r2` | Retained Force Barrage in normal, bright and side views. |
| `coverage_ranked_r1` | All 19 command cases in normal and bright views. |
| `coverage_ranked_r2` | All 19 cases in normal and side views after shape/readability revisions. |
| `coverage_ranked_r3` | Isolated Fireball surface comparison. |
| `coverage_ranked_final` | All 19 retained cases on bright terrain, before the test-party protection fix. |
| `coverage_ranked_durable` | Fireball, Bone Spray, Sudden Blight and final Splinter Volley with protected actors. Use these for late-phase area review. |
| `coverage_ranked_checks` | Two creatures aligned along Lightning Bolt's resolved line. |

Use `capture_coverage_round.ps1 -Round <name> -Group ranked`, optionally with `-View side`, `-View lit`, or `-Spell <id>`. `-Spell lightning-bolt -Line` places both enemies along the line. The ranked range uses level 6 casters, real slot/focus costs and player commands. Blazing Bolt and Splinter Volley explicitly select both enemies. No normal roster unlocks change.

## Review decisions

Round 1 Fireball remained an opaque balloon through 0.417 seconds. Round 2 shortens the body and perforates it during release, exposing recipients by about 0.283 seconds. The independent review preferred it at 8 native / 7.5 game. A final candidate reduces vertex displacement from .18 to .065 while retaining breakup timing; the mesh already has 32 radial segments and 20 rings.

The final Fireball displacement change is retained. Independent comparison found a smoother rim without restoring the long opaque hold; the score remains 8 / 7.5. The protected-party capture confirms that recipients stay visible after the shell breaks apart.

Blazing Bolt gains a pale core and eroded red taper. Noise Blast gains thin expanding fronts instead of thick ribbed lobes. Their independent round 2 scores are 7.5 / 7.5. Splinter Volley changes from a radial scatter to staggered narrow incoming groups; Bone Spray becomes a broader incoming fan with tumbling rebounds. Crashing Wave reduces foam clumps while retaining its travelling curl.

Final Splinter Volley adds larger separated leading pieces and opposing pale cut faces. Independent normal/side comparison improves it to 7 / 6.5; the short flat wood contacts remain modest at game distance. Bone Spray scores 7 / 6.5 and Crashing Wave 7.5 / 7.5. The ivory fan can resemble feathers briefly, and the wave still has panel-like crests.

Holy Light's pale ray and Admonishing Ray's paired recoil now remain visible at game distance. Both use camera-facing body geometry; the independent round 2 score is 7 / 7. Sudden Blight's lower matte fronds replace oversized glossy blades, with a green-to-brown outward collapse. Root review gives it 7 / 7. Spirit Link's calm mint circulation remains distinct from attacking wings and healing leaves, at 7.5 / 7.5.

Blistering Invective's larger asymmetric flame crown and visible voice arcs improve from 6 / 5.5 to 7.5 / 7.5 in independent review. Its smooth red hook still resembles a solid ornament. Sudden Bolt's descending fork remains at 7.5 / 7.5. Lightning Bolt's two-target capture shows both contacts along one line and clears afterward.

Force Barrage's stronger repeated pressure contacts improve from 6 to 7.5 / 7.5, but still resemble flat stars. Spout's curled tips and lower foam preserve the target silhouette at 7.5 / 7. Grease's wet sheen improves contrast at 7.5 / 7.5. These are retained improvements, not an 8/10 acceptance for every spell. Other limits include Slow's fine bands, Despair's heavy drape, Stupefy's occasional Z-like crown, small wood contacts and angular gold flame tongues.

## Validation

The C# build has zero errors and zero Ungilded warnings; the dependency reports 13 existing warnings. All 107 host tests pass. The final 19-case ranked command check passes 119 checks, including both selected recipients for Blazing Bolt and Splinter Volley and survival of the capture party. Normal and side round 2 captures passed the earlier 100-check version. The generated library passes particle/light/timeline audits for all 37 recipes.

The separate Lightning Bolt check confirms two target contacts and one continuous line. Electric Arc still passes its ordered two-target chain check. The Holy Light wall capture hides the contact behind solid scenery while exposing only shapes outside the wall silhouette. The ranked lifecycle check passes independent animated materials, pause, overlapping casts, delayed removal and encounter reset. Rendered combat smoke passes 16 checks before and after integration.

Large area spells could kill the half-health test party, removing enemy visuals before late capture frames. The range now grants its party the same 1000 temporary HP as its enemy dummies and checks party survival after every command. Fireball, Bone Spray, Sudden Blight and the final wood contact have protected-party recaptures. Earlier late-frame target disappearance is not evidence of VFX clearance.

All four protected-party normal, side and bright captures pass. Final bright review retains the improved wood contact at 7 / 6.5 and finds no new contrast failure. Fireball exposes both surviving recipients after the shell opens. No runtime errors were reported by these captures.

The initial audit counted 405 canonical Core registrations, including exploration-only spells. This batch maps 106 of those IDs plus the host Sudden Bolt. It fixes 14 of the audit's 16 unmapped preset runtime IDs; Embed Message and Levitate remain outside this combat batch. Most focus and exploration presentations, older shared assignments and universal 8/10 visual acceptance remain unfinished.

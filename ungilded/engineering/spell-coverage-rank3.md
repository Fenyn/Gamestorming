# Sorcerer spell coverage: rank 3

Audit date 2026-10-26. Audit only; no code was changed.

Source: `F:\dev\Pf2e.Core\Data\pf2e-source\packs\pf2e\spells\spells\rank-3` (all `system.level.value == 3`, common, with at least one tradition, no focus, ritual or cantrip trait), plus the 3rd-rank granted spell of every `class-features/bloodline-*.json`. All 13 gift spells are common, so the gift rule adds no uncommon spells. The extraction script is in the session scratchpad (`r3.py`) and is not kept in the repo.

## Counts

101 spells. A spell with several traditions counts once in each.

| Tradition | Spells | Core | Host preset | Missing |
|---|---|---|---|---|
| Arcane | 75 | 0 | 3 | 72 |
| Divine | 32 | 0 | 0 | 32 |
| Occult | 54 | 0 | 1 | 53 |
| Primal | 60 | 0 | 3 | 57 |
| **All** | **101** | **0** | **3** | **98** |

Complexity: S 32, M 54, L 15. The exploration table below covers 26 spells whose main effect is outside combat.

Host presets that exist today (`ungilded/scripts/data/PresetSpells.cs`):

- `freeplay-slow` is **wrong against the Remaster text**. It rolls Will; the pack says Fortitude. It applies slowed for 1 round on every degree; the pack says success = slowed 1 for 1 round, failure = slowed 1 for 1 minute, critical failure = slowed 2 for 1 minute. It has no heightened (6th) 10-target form.
- `preset-fireball` and `freeplay-lightning-bolt` match the pack (area, save, dice, heightening).
- `freeplay-searing-light` is a rank-3 legacy spell. It is not in the Remaster pack. Holy Light replaced it. It is not counted above.

Bloodline gifts at rank 3: Aberrant Vampiric Feast; Aesir Heroism; Angelic and Psychopomp Holy Light; Demonic Slow; Diabolic, Fey and Genie Enthrall; Draconic, Imperial and Wyrmblessed Haste; Elemental Wall of Wind; Hag Blindness; Harrow Wanderer's Guide; Nymph Animal Vision; Phoenix Fireball; Shadow Chilling Darkness; Undead Bind Undead.

## What the Core pipeline covers today

Read from `Pf2e.Core/Spellcasting/*.cs`, `Actions/SpellCastAction*.cs`, `Data/SpellContext.cs`, `Conditions/`, `Utilities/TileEffectRules.cs`, `Core/ReactionManager.cs`.

- One damage formula and one damage type per spell (`SpellDefinition.DamageFormula/DamageType`), spell attack or save with per-degree multipliers.
- One condition per spell with per-degree values and durations, a critical-failure extra condition, a success condition and persistent damage (`SpellConditionEffect`).
- Interval heightening of damage and healing only (`HeightenIncrement`, `HeightenBonusDamage`). Fixed heightening (target count, bonus value, duration at a named rank) has no field. Host `PresetSpells.AtRank` copies only formulas.
- Variable action cost (`SpellCostVariant`), burst/emanation/cone/line areas, single and multi target.
- Sustain registration plus a per-sustain hook (`SustainEffect.OnSustain`), with conditions removed when the spell ends (`SustainedSpellTracker`).
- Incapacitation degree shift (`SpellAction.cs:400`).
- Existing building blocks outside the spell pipeline: `ConditionTracker.ApplyQuickened(allowedTraits)`, `ConditionDefinition.BlocksReactions`, `ForcedMovementExecutor`, `CounteractCheck`, affliction stage effects, `ReactionManager` triggers (`Damage, Defense, Movement, Save, Action, Kill, FallLanding, MeleeHit`), `TileEffectData` (difficult, hazardous, concealment, blocking, condition zone, light, darkness).
- Tile effects reach the grid only through host-supplied `Func` hooks in `TileEffectRules` and map-placed `HazardDefinition`. No spell can create a zone today.
- No battle form, minion, teleport, two-round cast, contingency, or exploration-effect support was found (grep for `Polymorph|BattleForm|Minion|Teleport|Dismiss` in Core returns nothing).

## Lanes

`spell-coverage-rank1.md` did not exist when this audit finished, so these lane names are local. Reconcile with the rank-1 table when it lands.

| Lane | Meaning | Core today |
|---|---|---|
| DMG | Damage by spell attack or save, single target or area, interval heightening | Yes |
| DMG+ | Second damage type, extra damage against a trait (holy, unholy, metal), die size by target type, damage to temporary HP, trait-conditional persistent rider | No |
| COND | Save to one condition per degree | Yes |
| COND+ | Several conditions per degree, end-of-turn re-save, escalation each turn, end by Interact, action-trait flat check | Partial |
| HFIX | Fixed heightening (targets, bonus, duration, area at a named rank) | No |
| BUFF | No-save effect on a willing target: status bonus, resistance, speed, concealment, restricted quickened | Partial (per-spell condition definitions, like `Blessed`) |
| ITEM | Effect on a weapon or object | No (unverified) |
| ZONE | Spell-created grid area with duration: difficult terrain, concealment, save on enter / start / end of turn, hazard damage, sustain-to-move | No |
| WALL | Line placement: cover, LOS block, projectile filter, damage on entry, segment HP | No |
| FORCE | Forced movement from a spell, including pull toward a point | Partial (executor exists, no spell hook) |
| SUSTAIN | Sustain with a per-sustain effect | Yes (hook exists, no rank-3 subclasses) |
| REACT | Spell cast as a reaction from a slot on a trigger | Partial (manager exists, spell path unverified) |
| CONTING | 10-minute pre-cast that grants a reaction later | No |
| SELFMOVE | Caster moves as part of the spell: fly, leap, teleport, time-stopped Strides | No |
| FORM | Battle form | No |
| CONTROL | Take control of an existing creature as a minion | No |
| DELAY | Scheduled effect: end-of-turn ticks, effect after N rounds | No |
| COUNTER | Spell counteracts another magic effect (light, darkness, fire) | Partial (`CounteractCheck`) |
| VAR2R | Two-round cast | No |
| ACT | Spell that contains a Strike or grants an activity | No |
| EXPLORE | Exploration, travel, social or inventory effect | No |
| SENSE | Scrying or remote senses | No |

## Spell table

Actions: 1/2/3, R = reaction, 1m/10m = minutes. Heightening: `+N` interval, `@N` fixed rank. Status: Missing unless marked.

| id | name | trad | act | lanes | heightening | status | cx | blocking lane |
|---|---|---|---|---|---|---|---|---|
| agonizing-despair | Agonizing Despair | arc div occ | 2 | DMG, COND | +1 dmg | Missing | S | none (verify damage and condition both apply on a non-basic save) |
| animal-vision | Animal Vision | pri | 1m | SENSE, EXPLORE | none | Missing | S | SENSE |
| anointed-ground | Anointed Ground | div | 1m | ZONE, BUFF | none | Missing | M | ZONE (bonus vs chosen creature type) |
| antlion-trap | Antlion Trap | pri | 3 | ZONE, FORCE, COND | +2 area, pull | Missing | L | ZONE, FORCE |
| aqueous-orb | Aqueous Orb | arc pri | 2 | ZONE, SUSTAIN, COUNTER | none | Missing | L | ZONE (moving engulf) |
| behold-the-weave | Behold the Weave | div occ | 2 | COND+ | @7 | Missing | L | COND+ (action lock-in, needs AI and turn hook) |
| bind-undead | Bind Undead | arc div occ | 2 | CONTROL | none | Missing | M | CONTROL |
| blastback | Blastback | arc pri | R | REACT, DMG, FORCE | +2 area, dmg | Missing | M | REACT (`FallLanding` trigger exists) |
| blazing-dive | Blazing Dive | arc pri | 2 | SELFMOVE, DMG+ | +1 both dmg | Missing | M | SELFMOVE, DMG+ |
| blindness | Blindness | all four | 2 | COND | none | Missing | S | none (temporary immunity and permanent duration in spell path unverified) |
| blister-bomb | Blister Bomb | arc pri | 2 | COND, affliction | none | Missing | M | COND+ (spell-applied disease) |
| bottomless-stomach | Bottomless Stomach | arc occ pri | 3 | EXPLORE | @5 | Missing | S | EXPLORE |
| bracing-tendrils | Bracing Tendrils | arc occ | 2 | BUFF, FORCE | none | Missing | M | BUFF (hook on `ForcedMovementContext`) |
| cave-fangs | Cave Fangs | arc pri | 2 | DMG, ZONE | +1 dmg | Missing | M | ZONE |
| chilling-darkness | Chilling Darkness | div | 2 | DMG+, COUNTER | +1 dmg | Missing | M | DMG+ |
| claim-curse | Claim Curse | div occ | 2 | EXPLORE | none | Missing | M | EXPLORE (curse transfer model) |
| clairaudience | Clairaudience | arc occ | 1m | SENSE | none | Missing | S | SENSE |
| cloud-dragon-s-cloak | Cloud Dragon's Cloak | arc pri | R | REACT, BUFF | none | Missing | M | REACT (trigger: targeted by ranged attack) |
| coral-scourge | Coral Scourge | arc pri | 2 | COND+, DELAY | none | Missing | M | COND+ (escalation, Interact ends) |
| cozy-cabin | Cozy Cabin | arc occ | 1m | EXPLORE | none | Missing | S | EXPLORE |
| crashing-wave | Crashing Wave | arc pri | 2 | DMG | +1 dmg | Missing | S | none |
| crisis-of-faith | Crisis of Faith | div | 2 | DMG+, COND+ | +1 dmg | Missing | M | DMG+ (d8 vs divine casters) |
| croak-voice | Croak Voice | arc pri | 2 | COND+, DMG | +1 dmg | Missing | L | COND+ (flat check and damage on auditory actions) |
| cup-of-dust | Cup of Dust | arc occ pri | 3 | COND, EXPLORE | +3 | Missing | M | EXPLORE (hourly damage) |
| curse-of-lost-time | Curse of Lost Time | arc occ pri | 2 | DMG, COND | +1 dmg | Missing | M | ITEM (object branch); living branch text not fully read (unverified) |
| day-s-weight | Day's Weight | arc occ pri | 2 | COND+, HFIX | @6 targets | Missing | M | COND+ (fatigued and enfeebled together) |
| distracting-chatter | Distracting Chatter | arc occ | 2 | COND+, HFIX | @7 targets | Missing | M | COND+ |
| dive-and-breach | Dive and Breach | arc pri | 2 | SELFMOVE, DMG | +1 dmg | Missing | M | SELFMOVE (teleport) |
| dividing-trench | Dividing Trench | arc pri | 3 | WALL | +2 | Missing | M | WALL |
| dream-message | Dream Message | arc div occ | 10m | EXPLORE | @4 | Missing | S | EXPLORE |
| earthbind | Earthbind | arc pri | 2 | COND+ | none | Missing | M | COND+ (grounded; elevation model unverified) |
| elemental-absorption | Elemental Absorption | arc pri | 2 | BUFF, ACT | +3 | Missing | L | ACT (stored damage, granted release activity) |
| elemental-annihilation-wave | Elemental Annihilation Wave | arc pri | 2/3/2 rounds | DMG+, VAR2R, FORCE | +2 | Missing | L | VAR2R, DMG+ |
| enthrall | Enthrall | arc occ | 2 | COND, SUSTAIN | none | Missing | M | SUSTAIN (save for new entrants) |
| envenom-companion | Envenom Companion | pri | 2 | BUFF | +3 | Missing | M | companion support (unverified in host) |
| familiar-s-face | Familiar's Face | all four | 2 | SENSE | none | Missing | S | SENSE, companion support |
| feet-to-fins | Feet to Fins | arc pri | 2 | BUFF | @6 duration | Missing | S | BUFF (speed override) |
| fireball | Fireball | arc pri | 2 | DMG | +1 dmg | Host preset | S | none (move to Core) |
| focusing-hum | Focusing Hum | div occ | 1 | ZONE, SUSTAIN | none | Missing | M | ZONE (aura) |
| ghostly-weapon | Ghostly Weapon | arc occ | 2 | ITEM | none | Missing | S | ITEM |
| gravity-well | Gravity Well | arc occ | 2 | FORCE | none | Missing | M | FORCE (pull to point) |
| haste | Haste | arc occ pri | 2 | BUFF, HFIX | @7 targets | Missing | S | HFIX (`ApplyQuickened` exists) |
| heroism | Heroism | div occ | 2 | BUFF, HFIX | @6, @9 bonus | Missing | S | HFIX |
| holy-light | Holy Light | div pri | 2 | DMG+, COUNTER | +1 dmg | Missing | M | DMG+ |
| hypercognition | Hypercognition | occ | 1 | ACT | none | Missing | S | ACT (6 Recall Knowledge) |
| hypnotize | Hypnotize | arc occ | 2 | ZONE, COND | none | Missing | M | ZONE |
| impending-doom | Impending Doom | arc div occ | 2 | DELAY, COND, DMG | +1 dmg | Missing | M | DELAY |
| insect-form | Insect Form | arc pri | 2 | FORM | @4, @5 | Missing | L | FORM |
| lashing-rope | Lashing Rope | arc occ | 2 | SUSTAIN, ACT | +2 dmg | Missing | M | ACT (spell Strike on sustain) |
| levitate | Levitate | arc occ | 2 | BUFF, SUSTAIN | none | Missing | M | BUFF (elevation, unverified) |
| life-connection | Life Connection | div pri | 10m | CONTING | none | Missing | M | CONTING |
| lightning-bolt | Lightning Bolt | arc pri | 2 | DMG | +1 dmg | Host preset | S | none (move to Core) |
| lotus-walk | Lotus Walk | arc div pri | 2 | BUFF, ZONE | @4, @6 | Missing | M | ZONE (lily-pad trail), water terrain (unverified) |
| mad-monkeys | Mad Monkeys | pri | 2 | ZONE, SUSTAIN | none | Missing | L | ZONE (moving, three mischief modes) |
| magnetic-acceleration | Magnetic Acceleration | arc pri | 2 | DMG+ | +1 both dmg | Missing | M | DMG+ |
| mind-of-menace | Mind of Menace | all four | 10m | CONTING | none | Missing | M | CONTING |
| moonlight-ray | Moonlight Ray | div pri | 2 | DMG+, COUNTER | +1 dmg | Missing | M | DMG+ (silver, extra spirit) |
| moth-s-supper | Moth's Supper | occ pri | 2 | EXPLORE | +1 | Missing | S | EXPLORE |
| noxious-metals | Noxious Metals | arc | 2 | DMG, DMG+ | +1 dmg | Missing | M | DMG+ (rider for plant/wood) |
| one-with-stone | One with Stone | arc pri | 2 | EXPLORE | none | Missing | M | EXPLORE |
| oneiric-mire | Oneiric Mire | arc occ pri | 3 | ZONE, COND+ | none | Missing | L | ZONE |
| ooze-form | Ooze Form | arc occ | 2 | FORM | @4, @5, @8 | Missing | L | FORM |
| organsight | Organsight | all four | 2 | ACT | +1 | Missing | M | ACT (Recall Knowledge to precision rider) |
| paralyze | Paralyze | arc occ | 2 | COND+, HFIX | @7 targets | Missing | M | COND+ (end-turn re-save shortens) |
| phantom-prison | Phantom Prison | arc occ | 3 | COND+ | @8 targets | Missing | M | COND+ |
| pillar-of-water | Pillar of Water | arc pri | 3 | ZONE | none | Missing | M | ZONE (water volume) |
| positive-attunement | Positive Attunement | div pri | 2 | DELAY, SUSTAIN | +3 | Missing | M | DELAY |
| primal-chorus | Primal Chorus | pri | 3 | EXPLORE | +2 | Missing | S | EXPLORE |
| roaring-applause | Roaring Applause | arc div occ | 2 | COND+, SUSTAIN | @6 | Missing | M | COND+ |
| rouse-skeletons | Rouse Skeletons | arc div occ | 2 | ZONE, DMG, SUSTAIN | +2 dmg | Missing | M | ZONE |
| safe-passage | Safe Passage | arc div pri | 3 | ZONE | @5, @8 | Missing | M | ZONE |
| sand-form | Sand Form | arc pri | 2 | BUFF, HFIX | @5, @7 | Missing | S | HFIX |
| scrying-ripples | Scrying Ripples | all four | 1m | SENSE | @5 | Missing | S | SENSE |
| sculpt-sound | Sculpt Sound | occ | 2 | EXPLORE | @5 | Missing | S | EXPLORE |
| sea-of-thought | Sea of Thought | arc occ | 2 | ZONE | +1 radius | Missing | M | ZONE |
| secret-page | Secret Page | arc occ | 1m | EXPLORE | none | Missing | S | EXPLORE |
| shadow-projectile | Shadow Projectile | arc occ | R | REACT, DMG | +2 dmg | Missing | M | REACT (ally ranged attack trigger) |
| shadow-spy | Shadow Spy | occ pri | 1m | SENSE | none | Missing | S | SENSE |
| shared-invisibility | Shared Invisibility | arc occ | 2 | BUFF | @5 | Missing | M | BUFF (ends on hostile act, leash to emanation) |
| shift-blame | Shift Blame | arc occ | R | REACT, EXPLORE | none | Missing | S | EXPLORE |
| shifting-sand | Shifting Sand | arc pri | 3 | ZONE, SUSTAIN | @5, @7, @9 | Missing | L | ZONE |
| show-the-way | Show the Way | div pri | 10m | EXPLORE | @6 | Missing | S | EXPLORE |
| shrink-item | Shrink Item | arc | 10m | EXPLORE | none | Missing | S | EXPLORE |
| slow | Slow | arc occ pri | 2 | COND, HFIX | @6 targets | Host preset (wrong save and durations) | S | HFIX |
| soothing-blossoms | Soothing Blossoms | div pri | 2 | ZONE | none | Missing | M | ZONE |
| speak-with-plants | Speak with Plants | div occ pri | 2 | EXPLORE | @4 | Missing | S | EXPLORE |
| stinking-cloud | Stinking Cloud | arc pri | 2 | ZONE, COND | none | Missing | M | ZONE |
| tempest-cloak | Tempest Cloak | arc pri | 2 | BUFF, ZONE | none | Missing | M | ZONE (moves with target) |
| threefold-aspect | Threefold Aspect | occ pri | 1m | EXPLORE | none | Missing | S | EXPLORE |
| time-jump | Time Jump | arc occ | 1 | SELFMOVE | none | Missing | M | SELFMOVE (no reactions triggered) |
| time-pocket | Time Pocket | arc occ | 1m | EXPLORE | none | Missing | S | EXPLORE |
| vampiric-feast | Vampiric Feast | arc div occ | 2 | DMG+ | +1 dmg | Missing | S | DMG+ (temp HP from damage taken) |
| wall-of-shadow | Wall of Shadow | arc occ | 3 | WALL | @5, @7 | Missing | M | WALL |
| wall-of-thorns | Wall of Thorns | arc pri | 3 | WALL | +1 dmg, HP | Missing | L | WALL (segment HP) |
| wall-of-water | Wall of Water | arc pri | 3 | WALL, COUNTER | none | Missing | L | WALL (projectile filter) |
| wall-of-wind | Wall of Wind | arc pri | 3 | WALL | none | Missing | L | WALL (projectile filter, fliers) |
| wanderer-s-guide | Wanderer's Guide | div occ | 1m | EXPLORE | none | Missing | S | EXPLORE |
| warding-aggression | Warding Aggression | arc div pri | 2 | ACT, BUFF | none | Missing | M | ACT (spell with a Strike) |
| web-of-eyes | Web of Eyes | all four | 2 | BUFF, SENSE | none | Missing | M | SENSE (shared observation) |
| whirling-scarves | Whirling Scarves | div occ | 2 | BUFF | +2 | Missing | M | BUFF (concealed vs attacks only) |
| wooden-double | Wooden Double | arc occ pri | R | REACT, SELFMOVE | +1 HP | Missing | L | REACT (crit trigger, decoy absorbs) |

## Lanes this rank needs beyond ranks 1-2

Checked against the rank-1 and rank-2 pack by keyword (battle form, walls, two-round casts, contingency, reactions, summons, fixed heightening). Ranks 1-2 already need FORM (Pest Form, Animal Form), a first wall (Wall of Shrubs), VAR2R (Horizon Thunder Sphere, Inner Radiance Torrent), CONTING (Instant Armor, Lucky Number), REACT, summon minions and HFIX. New at rank 3:

1. **WALL with cover, segment HP and projectile filtering.** Wall of Shrubs only blocks sight. Wall of Thorns, Wind, Water and Dividing Trench need cover, damage per move action, HP per 10-foot section, and rules on which ranged attacks pass.
2. **CONTROL of an existing creature.** Bind Undead gives an enemy the minion trait. Summon lanes create allies but do not convert an enemy.
3. **DMG+ trait-conditional and multi-type damage.** Holy Light, Moonlight Ray, Chilling Darkness, Magnetic Acceleration, Blazing Dive, Elemental Annihilation Wave, Noxious Metals, Crisis of Faith. `SpellDefinition` has one formula and one type. Vampiric Feast needs damage-taken to temporary HP.
4. **SELFMOVE teleport and time stop.** Dive and Breach and Time Jump. Core has no teleport. Time Jump must suppress reactions to its movement.
5. **DELAY over rounds.** Impending Doom (resolves after 3 rounds), Positive Attunement and Coral Scourge (end-of-turn ticks).
6. **Pull toward a point.** Gravity Well and Antlion Trap. `ForcedMovementExecutor` exists; a pull-to-center helper and the spell hook do not (unverified whether ranks 1-2 need only push).
7. **Action lock-in.** Behold the Weave makes a creature commit to one action. This touches the AI planner and turn flow.
8. **Action-trait flat checks.** Croak Voice and Distracting Chatter make auditory actions and non-subtle casting need a flat check. Needs a pre-action hook on traits.
9. **Spell-granted activities and spell Strikes (ACT).** Elemental Absorption (stored damage, 2-action release), Lashing Rope, Warding Aggression, Organsight, Hypercognition.
10. **Moving ZONE that engulfs.** Aqueous Orb, Mad Monkeys, Rouse Skeletons, Shifting Sand. Zones may already be needed at ranks 1-2; the sustain-move and engulf parts are new (unverified).

## Exploration and utility spells: minimal faithful handling

Base: a Core `ExplorationEffect` record on the caster or party (spell id, rank, target, expiry: minutes, hours, or next daily preparation) plus named flags. Host story, map and rest code read the flags. No spell is dropped. The host has no exploration or travel layer that I found (unverified), so several items depend on open question 1.

| Spell | Proposed handling |
|---|---|
| Animal Vision | Story flag "seeing through animal X" for 1 hour. Scenes with an animal present can offer an extra observation line. Will save for unwilling animals. |
| Anointed Ground | Before an encounter on that map, apply a ZONE: +1 status bonus to AC, attacks, damage and saves for creatures inside against the chosen creature type, until next daily preparation. |
| Bottomless Stomach | Extra 10-Bulk container on the target's inventory for 1 hour; Interact to store or spit out; contents drop when it ends. |
| Claim Curse | Swap a curse condition between target and caster for 5 minutes, then swap back. Needs curses modelled as conditions. |
| Clairaudience | Remote listening point: scene option to hear a location within 500 feet for 10 minutes. |
| Cozy Cabin | Counts as shelter for rest; removes weather penalties for 12 hours; ends if the caster leaves. |
| Cup of Dust (hourly part) | Fatigued applies in combat. Hourly 1d4 (2d4 on crit fail) unhealable damage applies on each rest or travel tick for 1 day. |
| Dream Message | Story flag that delivers one fixed message to a known NPC at their next sleep. |
| Familiar's Face | Remote senses through a companion; Command an Animal as part of Sustain. Depends on companion support. |
| Life Connection, Mind of Menace | CONTING lane: cast out of combat, the caster starts encounters with the granted reaction until used or 24 hours pass. |
| Moth's Supper | Heal 2d4 per 10 minutes on rest ticks for 1 hour; +4d4 on the first successful Treat Wounds; blood-scent imprecise sense 30 feet in combat. |
| One with Stone | Caster becomes untargetable and cannot act outside the stone; expelled with 10d6 if the stone is damaged. Usable in combat as a hide. |
| Primal Chorus | +1 status bonus to the next initiative against a responding animal or beast; simple Coerce with responders until next daily preparation. |
| Safe Passage | ZONE 10×60 feet: +2 status to AC and saves and resistance 5 against hazards and environmental damage; prevents collapse. |
| Scrying Ripples, Shadow Spy, Web of Eyes | Remote-sense records. Web of Eyes in combat: a 1-action "share sight" that lets other targets use the sharer's observation states until its next turn. |
| Sculpt Sound | Disguise flag on a creature or object; Perception against spell DC to notice. |
| Secret Page | Item text swap flag with password. |
| Shift Blame | Reaction that changes an NPC's memory flag about who attacked or failed the social check; Will save, 24-hour immunity. |
| Show the Way, Wanderer's Guide | Travel modifiers for difficult terrain (3/4 and 1/2 speed; Wanderer's Guide halves the penalty on one route). No encounter effect. |
| Shrink Item | Item becomes coin-size with negligible Bulk until next daily preparation or until tossed. |
| Speak with Plants | Dialogue unlock for plants for 1 hour (8 hours at rank 4). |
| Threefold Aspect | Disguise state with three ages; +4 status to Deception to pass as that age; swap by Sustain. |
| Time Pocket | Item removed from inventory and returned at expiry, on Dismiss, at caster 0 HP or on recast. |
| Hypercognition | In combat, 6 free Recall Knowledge checks; out of combat the same against a scene subject. |
| Organsight | Recall Knowledge (Medicine) then a 4d6 precision rider on the next piercing or slashing hit; +2/-2 Medicine for 1 minute. |

## Proposed parallel batches

Order: B0 first, then B1-B8 in parallel, then B9. Every new file listed belongs to one batch only. Paths under `F:\dev\Pf2e.Core\Pf2e.Core\` unless marked host. Core changes stay additive so Delve keeps building.

| Batch | Lanes | Spells | Owns |
|---|---|---|---|
| B0 schema | all | none | `Spellcasting/SpellDefinition.cs`, `Spellcasting/SpellCostVariant.cs`, `Data/SpellContext.cs`. Adds data-only fields: extra damage list with trait predicate, fixed heighten entries, condition list per degree, zone spec, wall spec, reaction trigger, pull spec, delay spec. No behaviour. |
| B1 damage | DMG, DMG+, COUNTER | Agonizing Despair, Crashing Wave, Fireball, Lightning Bolt, Holy Light, Moonlight Ray, Chilling Darkness, Magnetic Acceleration, Noxious Metals, Crisis of Faith, Vampiric Feast, Curse of Lost Time | `Actions/SpellCastAction.Execution.cs`, new `Spellcasting/Damage/*.cs`, new `Spellcasting/Catalog/Rank3DamageSpells.cs` |
| B2 conditions | COND, COND+, HFIX | Blindness, Slow, Day's Weight, Distracting Chatter, Paralyze, Phantom Prison, Roaring Applause, Coral Scourge, Croak Voice, Earthbind, Blister Bomb, Behold the Weave, Enthrall | `Spellcasting/SpellConditionEffect` split into `Spellcasting/Conditions/*.cs` (new), `Spellcasting/Heightening/*.cs` (new), `Spellcasting/Catalog/Rank3ConditionSpells.cs` |
| B3 buffs | BUFF, ITEM | Haste, Heroism, Sand Form, Feet to Fins, Shared Invisibility, Whirling Scarves, Bracing Tendrils, Levitate, Ghostly Weapon, Envenom Companion, Tempest Cloak (effect part) | new `Conditions/SpellEffects/*.cs`, `Spellcasting/Catalog/Rank3BuffSpells.cs` |
| B4 zones and walls | ZONE, WALL, FORCE, SUSTAIN | Cave Fangs, Hypnotize, Stinking Cloud, Sea of Thought, Oneiric Mire, Antlion Trap, Gravity Well, Rouse Skeletons, Shifting Sand, Aqueous Orb, Mad Monkeys, Pillar of Water, Soothing Blossoms, Focusing Hum, Safe Passage, Anointed Ground, Lotus Walk, the four walls, Dividing Trench | new `Spellcasting/Zones/*.cs`, `Utilities/TileEffectRules.cs`, `Utilities/ForcedMovementExecutor.cs` (pull helper), host new `scripts/rules/SpellZoneBridge.cs`, `Spellcasting/Catalog/Rank3ZoneSpells.cs` |
| B5 reactions | REACT, CONTING | Blastback, Cloud Dragon's Cloak, Shadow Projectile, Wooden Double, Shift Blame (combat part), Life Connection, Mind of Menace | `Core/ReactionManager.cs`, new `Spellcasting/Reactions/*.cs`, `Spellcasting/Catalog/Rank3ReactionSpells.cs` |
| B6 movement, control, delay | SELFMOVE, CONTROL, DELAY, VAR2R, ACT | Blazing Dive, Dive and Breach, Time Jump, Bind Undead, Impending Doom, Positive Attunement, Elemental Annihilation Wave, Elemental Absorption, Lashing Rope, Warding Aggression, Organsight, Hypercognition | new `Spellcasting/Movement/*.cs`, new `Spellcasting/Scheduling/*.cs`, new `Spellcasting/Control/*.cs`, `Spellcasting/Catalog/Rank3ActiveSpells.cs` |
| B7 forms | FORM | Insect Form, Ooze Form | data only in `Spellcasting/Catalog/Rank3FormSpells.cs`; the form engine belongs to whichever batch builds Pest Form / Animal Form at ranks 1-2 |
| B8 exploration | EXPLORE, SENSE | the rows in the exploration table not covered above | new `Spellcasting/Exploration/*.cs`, `Spellcasting/Catalog/Rank3ExplorationSpells.cs`, host new `scripts/story/ExplorationSpellFlags.cs` |
| B9 host migration | none | Fireball, Lightning Bolt, Slow, Searing Light | host `scripts/data/PresetSpells.cs`, `PresetSpells.Ranks.cs`, `PresetClasses.cs`, `PresetDeities.cs`, `PresetCharacters.cs`. Points presets at Core catalog ids and fixes Slow. Runs after B1 and B2. |

Shared risks:

- The AI planner (`AI/Planning/SpellPlanNode.cs`) has to score zones, buffs, reactions and walls. No batch owns it above. I suggest one more batch after B1-B6, or each batch adds its own `SpellPlanNode.<Lane>.cs` partial file.
- If B0 is skipped, B1, B2 and B4 all edit `SpellDefinition.cs` at once.
- Rank-1 and rank-2 audits will propose their own lane batches. Zone, reaction, form and HFIX engine work should have one owner across ranks.

## Open questions

Does Ungilded have, or plan, an exploration and travel layer? If not, the travel spells (Show the Way, Wanderer's Guide) and rest-tick spells become story flags only.

Does the host support animal companions, familiars or eidolons? Envenom Companion and Familiar's Face need one.

Should spell data be hand-authored C# catalogs in Core, or loaded from the pack through the existing `Pf2e.Core/Import/SpellImporter.cs`? Loading from the pack changes most batches to "parse plus resolver".

Should `freeplay-searing-light` (legacy, not in the Remaster pack) be removed, or kept for existing loadouts?

Do you want the `freeplay-slow` save and durations fixed now, ahead of the Core migration?

Are uncommon rank-3 spells outside the bloodline gifts out of scope? They are excluded here.

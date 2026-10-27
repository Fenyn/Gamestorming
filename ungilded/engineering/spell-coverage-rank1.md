# Rank-1 spell coverage audit

Audit date 2026-10-26. Audit only, no code changed. Scope: every common rank-1 spell in `F:\dev\Pf2e.Core\Data\pf2e-source\packs\pf2e\spells\spells` (cantrips, focus and rituals excluded), plus uncommon rank-1 spells granted as a sorcerous gift. Level-0 content is in `sorcerer-coverage.md` and level-1 feats in `sorcerer-coverage-l1-feats.md`; neither is repeated here.

## Summary

- 133 common rank-1 spells. No sorcerous gift at rank 1 is uncommon, so the gift list adds nothing. The bloodline column in section 2 marks the 16 gift spells.
- Status: 2 in Core (Heal, Harm), 8 as host presets, 123 missing.
- Per tradition: arcane 98 (7 host, 91 missing), primal 74 (1 Core, 4 host, 69 missing), occult 67 (5 host, 62 missing), divine 43 (2 Core, 2 host, 39 missing).
- Complexity: 62 S, 54 M, 17 L.
- 6 spells need no new lane today: Acidic Burst, Animal Allies, Breathe Fire, Enfeeble, Sacred Beasts, Signal Skyrocket (the last needs a ceiling flag on the map).
- 38 spells are exploration or utility with no direct combat rule (section 3).
- 26 of the 133 come from pre-Remaster books (Secrets of Magic, Core Rulebook, APG and others). They are marked "(legacy)" in the table. See question 1.
- Flick's elemental gifts at rank 1: Breathe Fire (fire), Tailwind (air), Pummeling Rubble (earth), Thunderstrike (metal), Hydraulic Push (water), Cleanse Cuisine (wood).

### Host preset errors found

The eight host presets do not match the pack. These change numbers a player sees.

| Preset | Pack rule | Host today |
| --- | --- | --- |
| Breathe Fire | heightened (+1) +2d6 | +1d6 |
| Thunderstrike | basic Reflex, 1d12 electricity + 1d4 sonic, metal clumsy rider | spell attack, 2d12 electricity |
| Enfeeble | Enfeebled 1 (until your next turn) / 2 (1 minute) / 3 by degree | 0 / 1 / 2, 1 round |
| Fear | crit fail adds Fleeing; 3rd rank targets 5 | no Fleeing, no heightening |
| Force Barrage | 1 to 3 actions, one 1d4+1 shard per action, heightened (+2) one more shard per action | fixed 2 actions, 2d4+2 |
| Grim Tendrils | rank 1, persistent bleed equal to rank on a failure | rank 2, no bleed |
| Soothe | +2 status bonus to saves vs mental for 1 minute | healing only |
| Shocking Grasp | +1 attack and persistent electricity vs metal | no metal rider; legacy CRB print |

Other host spells (Sudden Bolt, Acid Arrow, Scorching Ray, Lightning Bolt, Slow and others) are not rank 1 and were not checked.

## 1. Mechanic lanes

Key files are under `F:\dev\Pf2e.Core\Pf2e.Core\` unless marked host.

| Lane | Code | Core today | Key types and files | Missing |
| --- | --- | --- | --- | --- |
| Spell attack damage | ATK | yes | `SpellDefinition.DefenseType=SpellAttack`, `SpellAction.ResolveSpellAttackAsync`, `ApplyDamageToTarget` | - |
| Basic save damage | BSAVE | yes | `DefenseType=BasicSave`, `ApplySaveDamageMultiplier` | - |
| Non-basic save, damage and one condition per degree | SAVE | yes | `DefenseType=Save`, `DamageOn*` multipliers, `SpellConditionEffect` (ValueOn*, DurationOn*, SuccessCondition, CritFailureExtraCondition) in `Spellcasting/SpellDefinition.cs`, `SpellAction.ApplyConditionByDegree` | - |
| Several conditions per degree | COND | partial | same slot as SAVE | Only one main condition, one success condition and one crit-fail extra. Befuddle, Dizzying Colors, Briny Bolt, Phantom Pain need a list of effects per degree. |
| Area | AREA | yes | `Data/AreaDefinition.cs`, `AreaType` Burst/Emanation/Cone/Line, `SpellCastAction.BuildSelfCenteredResult` | Update 2026-10-26: placed squares (`AreaType.Squares`, `ContiguousSquares`), cubes, area growth on heightening and the altitude filter exist now. Line of effect: a burst's centre, a cube's corner and each chosen square need line of effect from the caster and cannot be in a wall; areas, zone footprints and area targets stop at walls (`Utilities/AreaLineOfEffect.cs`). Walls are the WALL lane. Update 2026-10-26 (later): targeted spells need line of effect to each target (`Utilities/SpellLineOfEffect.cs`) in Core validation, the host target highlight and the AI. The AI places helpful areas (heals, buffs) on allies (`SpellPlanNode.HelpfulAreas.cs`). Update 2026-10-26 (area 4): the AI plans and casts aimed areas that live on a cost variant, harmful and helpful (`SpellPlanNode.AimedArea`), and aims a self-centred cone or line variant at the best group instead of valuing it as an emanation; the player aims one too. Range applies to every target of a creature-targeted variant (`SpellAction.TargetNeedsRange`). |
| Multi-target | MULTI | yes | `MaxTargets`, `AllowDuplicateTargets`, `ExecuteMultiTargetAsync` | - |
| Variable action cost | VAR | partial | `Spellcasting/SpellCostVariant.cs` (heal, damage, range, targets, area per variant) | Variants cannot change the condition, push distance, damage per target count (Force Barrage shards), or span rounds (Horizon Thunder Sphere). |
| Healing | HEAL | yes | `HealingFormula`, `ApplyHealingToTarget`, `HealingRollContext`, `DivineSpellCatalog` | Spirit Link transfer needs SUSTAIN-style turn hook. |
| Interval heightening | (column) | yes | `HeightenIncrement`, `HeightenBonusDamage/Healing/FlatValue`, host `PresetSpells.Ranks.cs AtRank` | Persistent damage dice do not heighten (Phantom Pain, Grim Tendrils). |
| Fixed-rank heightening | FIXHT | no | only `HeightenNotes` (string) | A per-rank override table on the definition (targets, durations, bonuses, rules). 41 spells use it. |
| Buff or debuff with duration | EFFECT | partial | `Conditions/ConditionDefinition.cs` `StatModifiers` (`StatModifierData`), `DefenseType=None` resolves as Failure so `ValueOnFailure` applies | No spell-effect catalog of definitions; no "until next daily preparations" duration for spells; no Dismiss action; no conditional modifier ("vs creatures other than you"). |
| Emanation aura that moves with the caster | AURA | partial | `RuleEvents/Auras/AuraSystem.cs`, `IAuraProvider`, `EncounterAuras`; conditions `Blessed`, `Protected` exist with no users | No spell aura provider; no radius growth on Sustain; no save-on-entry for Bane/Malediction. |
| Temporary HP | THP | partial | `CharacterComponents/Health.cs` `TempHP` | No spell field to grant it. |
| Persistent damage | PERSIST | partial | `SpellConditionEffect.PersistentDamageDice`, `ConditionDamageType` | Shares the single condition slot; no heightening of the dice; no rank-based flat bleed. |
| Second damage type | MULTIDMG | partial | `DamageRollContext.BonusDamage` with its own type | No definition field; Thunderstrike needs two partitions. |
| Sustain | SUSTAIN | partial | `CharacterComponents/SustainedSpellTracker.cs`, `Actions/SustainSpellAction.cs`, `Spellcasting/SustainEffect.cs` | `SustainEffect` has no subclass anywhere. |
| Repeat attack action granted by the spell | REPEAT | no | - | A temporary granted action (Biting Words, Camel Spit). |
| Summon | SUMMON | no | `Core/EncounterCompanions.cs` registers companions; host `rules/EidolonLink.cs` | Summon trait rules (level table, minion with 2 actions on Sustain, despawn), creature choice. |
| Forced movement | FORCED | partial | `Utilities/ForcedMovementExecutor.cs`, `RuleEvents/Contexts/ForcedMovementContext.cs` | `SpellCastAction` remarks and `ResolveTargetEffects` still say forced movement is omitted. No spell field for push/pull distance per degree. |
| Terrain and zones | TERRAIN | no | `Data/TileEffectData.cs`, `TileEffectType`, `Utilities/TileEffectRules.cs` (delegates only) | The `TileEffectManager` that owns zones was in the Unity assembly and is not ported to Core or the host. |
| Created object with HP or cover | OBJECT | no | cover in `GridSpatialRules` (R11) | Spell-made walls, trees, gems, tethers with AC/HP. |
| Counteract | COUNTER | no | `ImportedSpell.Counteraction` flag only | Counteract check and rank rules. |
| Reaction-time spell | REACT | not verified, likely no | `BaseAction.IsReaction`; reaction prompts exist for features | A spell-trigger subscription (falling, ranged attack, crit-failed save). |
| Weapon or unarmed buff | STRIKEMOD | partial | `AttackRollContext`, `DamageRollContext`, `Equipment` striking levels | No temporary rune or striking override from a spell. |
| Affliction | AFFLICT | partial | `RuleEvents/Contexts/AfflictionStageContext.cs`, `Condition.PoisonAffliction` | No disease/poison definition built from a spell (Goblin Pox, Spider Sting). |
| Fortune / misfortune | FORTUNE | partial | `SkillCheckContext.Fortune/Misfortune`, `Utilities/CheckRerollRules.cs` | Attack-roll fortune not found (not verified). |
| Battle form | FORM | no | - | Pest Form. |
| Self movement from a spell | MOVE | partial | `Actions/JumpAction.cs`, Stride/Swim | Spell wrapper. |
| Action control | CONTROL | no | `Condition.Controlled`, `Fleeing` | Forced action choice for AI and player (Command, Deja Vu, Agitate, Sanctuary). |
| Trait-conditional rider | TRAIT | partial | target traits readable | Per-spell riders vs metal, undead, water/plant. |
| Nonlethal | NONLETHAL | not verified | - | Not found in the spell pipeline. |
| Weakness grant | WEAK | not verified | - | A condition that adds weakness. |
| Exploration / utility | UTIL | no | - | See section 3. |

### Import

`Import/SpellImporter.cs` maps pack JSON to `ImportedSpell` (name, rank, traditions, traits, action cost, range, target, area, save type and basic flag, damage entries, interval and fixed heightening, duration text, counteraction flag). Nothing converts `ImportedSpell` to `SpellDefinition`; `Core/CreatureActionBuilder.cs` says that conversion is "explicitly deferred". Degree-of-success effects are prose. On 2026-10-26 the user removed the runtime spell import from the host (tracker O04). So the pack can now be only an offline source or a test oracle (question 2).

## 2. Spell table

Lanes use the codes from section 1. Blockers are the lanes that are not "yes" today. Heightening comes from the description text. Traditions: A arcane, D divine, O occult, P primal.

| id | Name | Trad | Actions | Lanes | Heightening | Status | Cx | Blockers | Gift of | Source | Note |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| acidic-burst | Acidic Burst | AP | 2 | BSAVE AREA | +1 | Missing | S | - |  | Lost Omens Divine Mysteries |  |
| admonishing-ray | Admonishing Ray | AD | 2 | ATK NONLETHAL | +1 | Missing | S | NONLETHAL |  | #158: Sixty Feet Under (legacy) |  |
| agitate | Agitate | AO | 2 | SAVE EFFECT CONTROL | +1 | Missing | M | EFFECT CONTROL |  | Lost Omens Divine Mysteries | end-of-turn damage unless it moved; duration by degree |
| air-bubble | Air Bubble | ADP | reaction | REACT UTIL | - | Missing | S | REACT UTIL |  | Player Core |  |
| alarm | Alarm | ADOP | 10 minutes | UTIL FIXHT | 3rd | Missing | S | UTIL FIXHT |  | Player Core |  |
| animal-allies | Animal Allies | P | 2 | BSAVE AREA | +1 | Missing | S | - |  | Secrets of Magic (legacy) |  |
| animate-rope | Animate Rope | AO | 2 | SUSTAIN SAVE COND | +2 | Missing | L | SUSTAIN COND |  | Advanced Player's Guide (legacy) | command menu per Sustain |
| ant-haul | Ant Haul | AP | 2 | UTIL | - | Missing | S | UTIL |  | Player Core |  |
| anticipate-peril | Anticipate Peril | AO | 2 | EFFECT | +2 | Missing | S | EFFECT |  | Lost Omens Divine Mysteries | next initiative roll; InitiativeContext exists |
| bane | Bane | DO | 2 | AURA SAVE SUSTAIN COUNTER | - | Missing | M | AURA SUSTAIN COUNTER |  | Player Core | radius grows on Sustain |
| befuddle | Befuddle | AO | 2 | SAVE COND | - | Missing | M | COND |  | Lost Omens Divine Mysteries | two conditions per degree |
| benediction | Benediction | D | 2 | AURA SUSTAIN COUNTER | - | Missing | M | AURA SUSTAIN COUNTER |  | Lost Omens Divine Mysteries |  |
| biting-words | Biting Words | O | 2 | ATK SUSTAIN REPEAT | +1 | Missing | M | SUSTAIN REPEAT |  | Secrets of Magic (legacy) | 1-action repeat attack, 3 total |
| bless | Bless | DO | 2 | AURA SUSTAIN COUNTER | - | Missing | M | AURA SUSTAIN COUNTER |  | Player Core |  |
| breadcrumbs | Breadcrumbs | ADOP | 1 minute | UTIL FIXHT | 2nd, 3rd | Missing | S | UTIL FIXHT |  | Secrets of Magic (legacy) |  |
| breathe-fire | Breathe Fire | AP | 2 | BSAVE AREA | +1 | Host preset | S | - | elemental, phoenix | Player Core | host heightens +1d6; pack says +2d6 |
| briny-bolt | Briny Bolt | AP | 2 | ATK COND | +1 | Missing | M | COND |  | Adventure Path: Gatewalkers | blinded/dazzled by degree; Interact ends blinded |
| buffeting-winds | Buffeting Winds | P | 2 | BSAVE AREA NONLETHAL TRAIT FORCED | +1 | Missing | M | NONLETHAL TRAIT FORCED |  | Lost Omens Knights of Lastwall (legacy) | undead pushed/prone |
| buoyant-bubbles | Buoyant Bubbles | AP | 1 | UTIL FIXHT | 4th | Missing | S | UTIL FIXHT |  | Rage of Elements |  |
| camel-spit | Camel Spit | AP | 2 | ATK SUSTAIN REPEAT COND | +1 | Missing | M | SUSTAIN REPEAT COND |  | Howl of the Wild |  |
| carryall | Carryall | AO | 2 | UTIL SUSTAIN FIXHT | 4th | Missing | S | UTIL SUSTAIN FIXHT |  | Player Core 2 |  |
| charm | Charm | AOP | 2 | SAVE CONTROL FIXHT | 4th, 8th | Missing | M | CONTROL FIXHT | diabolic, fey, nymph | Player Core |  |
| chilling-spray | Chilling Spray | AP | 2 | SAVE AREA EFFECT | +1 | Missing | S | EFFECT |  | Player Core 2 | non-basic save damage works; speed penalty needs an effect |
| cleanse-cuisine | Cleanse Cuisine | DP | 2 | UTIL | +2 | Missing | S | UTIL | elemental | Player Core |  |
| command | Command | ADO | 2 | SAVE CONTROL FIXHT | 5th | Missing | L | CONTROL FIXHT |  | Player Core | five command options drive AI |
| concordant-choir | Concordant Choir | DO | 1 to 3 | VAR BSAVE AREA | +1 | Missing | M | VAR |  | Player Core 2 | per-variant area shape |
| conductive-weapon | Conductive Weapon | AP | 2 | STRIKEMOD TRAIT | - | Missing | M | STRIKEMOD TRAIT |  | Rage of Elements | temporary shock rune |
| create-water | Create Water | ADP | 2 | UTIL | - | Missing | S | UTIL |  | Player Core |  |
| curse-of-recoil | Curse of Recoil | DO | reaction | REACT SAVE COND EFFECT | - | Missing | M | REACT COND EFFECT |  | Battlecry! | trigger: enemy ranged attack |
| dehydrate | Dehydrate | AP | 2 | BSAVE AREA PERSIST TRAIT | +2 | Missing | M | PERSIST TRAIT |  | Rage of Elements | degree worse for water/plant; recurring save |
| disguise-magic | Disguise Magic | AO | 1 minute | UTIL FIXHT | 2nd | Missing | S | UTIL FIXHT |  | Player Core |  |
| dizzying-colors | Dizzying Colors | AO | 2 | SAVE AREA COND | - | Missing | M | COND |  | Player Core | stunned + blinded + dazzled by degree |
| draw-ire | Draw Ire | AO | 2 | SAVE EFFECT | +1 | Missing | M | EFFECT |  | Secrets of Magic (legacy) | penalty vs creatures other than caster |
| deja-vu | Déjà Vu | AO | 2 | SAVE CONTROL | - | Missing | L | CONTROL |  | Player Core 2 | repeat last turn actions |
| echoing-weapon | Echoing Weapon | ADO | 2 | STRIKEMOD | +2 | Missing | M | STRIKEMOD |  | Secrets of Magic (legacy) | counts Strikes, discharge at turn end |
| endure | Endure | AO | 1 | THP | +1 | Missing | S | THP |  | Lost Omens Divine Mysteries |  |
| enfeeble | Enfeeble | ADO | 2 | SAVE | - | Host preset | S | - |  | Player Core | host values wrong: pack is Enfeebled 1/2/3 with per-degree durations |
| fashionista | Fashionista | AO | 2 | UTIL | +2 | Missing | S | UTIL |  | Lost Omens Firebrands (legacy) |  |
| fear | Fear | ADOP | 2 | SAVE FIXHT | 3rd | Host preset | S | FIXHT | demonic, draconic | Player Core | host misses fleeing on crit fail and 3rd-rank 5 targets |
| fleet-step | Fleet Step | AP | 2 | EFFECT | - | Missing | S | EFFECT |  | Player Core |  |
| flourishing-flora | Flourishing Flora | AP | 2 | BSAVE AREA COND | +1 | Missing | M | COND |  | Rage of Elements | plant choice picks type and crit-fail rider |
| fold-metal | Fold Metal | A | 2 | UTIL FIXHT | 3rd | Missing | S | UTIL FIXHT |  | Rage of Elements |  |
| foraging-friends | Foraging Friends | P | 10 minutes | UTIL FIXHT | 3rd, 5th | Missing | S | UTIL FIXHT |  | Howl of the Wild |  |
| force-barrage | Force Barrage | AO | 1 to 3 | VAR MULTI | +2 | Host preset | S | VAR | imperial | Player Core | host fixes 2 actions; RAW is 1-3 shards, dup targets |
| forced-mercy | Forced Mercy | DO | 2 | SAVE CONTROL NONLETHAL FIXHT | 4th | Missing | M | CONTROL NONLETHAL FIXHT |  | Battlecry! |  |
| gentle-landing | Gentle Landing | AP | reaction | REACT UTIL | - | Missing | S | REACT UTIL |  | Player Core | FallDamageContext exists |
| goblin-pox | Goblin Pox | AP | 2 | AFFLICT | - | Missing | M | AFFLICT |  | Player Core |  |
| gravitational-pull | Gravitational Pull | AO | 1 to 3 | VAR SAVE FORCED | - | Missing | M | VAR FORCED |  | Secrets of Magic (legacy) | pull toward caster |
| grease | Grease | AP | 2 | AREA TERRAIN SAVE COND | - | Core (ZONE-1) | L | - |  | Player Core | area or object mode, both built; object mode greases any held item of Bulk 1 or less (shields too), -2 to every check using it (attacks, maneuvers made with it, Medicine actions using a greased healer's toolkit), one effect per item that survives a snapshot, a critical failure drops the item (weapon, shield or other) in an adjacent square where the board shows it and Pick Up Ground Item takes it back, the greased mark is in the item snapshot, Skip on the item prompt cancels |
| grim-tendrils | Grim Tendrils | AO | 2 | SAVE AREA PERSIST | +1 | Host preset | M | PERSIST | shadow | Player Core | host has rank 2 and no bleed; pack is rank 1 |
| gust-of-wind | Gust of Wind | AP | 2 | AREA SAVE FORCED COND TERRAIN | - | Missing | L | FORCED COND TERRAIN |  | Player Core | lingering line until next turn |
| harm | Harm | D | 1 to 3 | VAR HEAL BSAVE AREA | +1 | Core | M | VAR | undead | Player Core |  |
| heal | Heal | DP | 1 to 3 | VAR HEAL BSAVE AREA | +1 | Core | M | VAR | angelic, psychopomp | Player Core |  |
| helpful-steps | Helpful Steps | ADOP | 2 | UTIL | +1 | Missing | S | UTIL |  | Lost Omens Firebrands (legacy) |  |
| hippocampus-retreat | Hippocampus Retreat | AP | 2 | ATK MOVE | +1 | Missing | M | MOVE |  | Howl of the Wild | requires water; caster swims |
| horizon-thunder-sphere | Horizon Thunder Sphere | AP | 2 to 2 rounds | VAR ATK COND | +1 | Missing | M | VAR COND |  | Secrets of Magic (legacy) | 3-action version spans 2 rounds |
| hydraulic-push | Hydraulic Push | AP | 2 | ATK FORCED | +1 | Missing | S | FORCED | elemental | Player Core |  |
| ill-omen | Ill Omen | O | 2 | SAVE FORTUNE | - | Missing | M | FORTUNE | harrow | Player Core | misfortune on attack and skill rolls |
| illusory-disguise | Illusory Disguise | AO | 2 | UTIL FIXHT | 3rd, 4th, 7th | Missing | S | UTIL FIXHT | genie, hag | Player Core |  |
| illusory-object | Illusory Object | AO | 2 | UTIL FIXHT | 2nd, 5th | Missing | S | UTIL FIXHT |  | Player Core |  |
| imprint-message | Imprint Message | O | 2 | UTIL | - | Missing | S | UTIL |  | Player Core 2 |  |
| infuse-vitality | Infuse Vitality | D | 1 to 3 | VAR MULTI STRIKEMOD FIXHT | 3rd, 5th | Missing | M | VAR STRIKEMOD FIXHT |  | Player Core | targets = actions |
| instant-pottery | Instant Pottery | AP | 1 minute | UTIL FIXHT | 2nd, 3rd | Missing | S | UTIL FIXHT |  | Rage of Elements |  |
| interposing-earth | Interposing Earth | AP | reaction | REACT OBJECT FIXHT | 4th | Missing | M | REACT OBJECT FIXHT |  | Rage of Elements | standard cover vs trigger |
| invisible-item | Invisible Item | AO | 2 | UTIL FIXHT | 3rd, 7th | Missing | S | UTIL FIXHT |  | Player Core 2 |  |
| item-facade | Item Facade | AO | 2 | UTIL FIXHT | 2nd, 3rd | Missing | S | UTIL FIXHT |  | Player Core |  |
| jump | Jump | AP | 1 | MOVE FIXHT | 3rd | Missing | S | MOVE FIXHT |  | Player Core | Core JumpAction exists |
| juvenile-companion | Juvenile Companion | P | 2 | EFFECT FIXHT | 2nd | Missing | M | EFFECT FIXHT |  | Secrets of Magic (legacy) | size, reach, speed, weakness on companion |
| kinetic-ram | Kinetic Ram | AO | 1 to 3 | VAR SAVE FORCED AREA | - | Missing | M | VAR FORCED |  | Dark Archive (Remastered) |  |
| leaden-steps | Leaden Steps | AP | 2 | SAVE COND WEAK SUSTAIN | +1 | Missing | M | COND WEAK SUSTAIN |  | Player Core 2 |  |
| liberating-command | Liberating Command | O | 1 | CONTROL | - | Missing | M | CONTROL |  | Lost Omens Divine Mysteries | grants a reaction Escape; Core EscapeAction exists |
| lock | Lock | ADO | 2 | UTIL FIXHT | 2nd | Missing | S | UTIL FIXHT |  | Player Core |  |
| lose-the-path | Lose the Path | OP | reaction | REACT SAVE TERRAIN | - | Missing | M | REACT TERRAIN |  | Secrets of Magic (legacy) | per-creature difficult terrain |
| magic-stone | Magic Stone | DP | 1 to 3 | VAR STRIKEMOD | - | Missing | M | VAR STRIKEMOD |  | Advanced Player's Guide (legacy) | temporary +1 striking disrupting bullets |
| malediction | Malediction | D | 2 | AURA SAVE SUSTAIN COUNTER | - | Missing | M | AURA SUSTAIN COUNTER |  | Lost Omens Divine Mysteries |  |
| mending | Mending | ADOP | 10 minutes | UTIL FIXHT | 2nd, 3rd | Missing | S | UTIL FIXHT |  | Player Core |  |
| message-rune | Message Rune | AO | 5 minutes | UTIL | +2 | Missing | S | UTIL |  | Lost Omens Divine Mysteries |  |
| mindlink | Mindlink | AO | 2 | UTIL | - | Missing | S | UTIL |  | Player Core |  |
| mud-pit | Mud Pit | AP | 3 | AREA TERRAIN | - | Missing | M | TERRAIN |  | Player Core 2 |  |
| mystic-armor | Mystic Armor | ADOP | 2 | EFFECT FIXHT | 4th, 6th, 8th, 10th | Missing | M | EFFECT FIXHT | aesir, wyrmblessed | Player Core | item bonus AC, unarmored proficiency, lasts to daily prep |
| necromancers-generosity | Necromancer's Generosity | AD | 2 | HEAL EFFECT SUMMON | +1 | Missing | M | EFFECT SUMMON |  | Secrets of Magic (legacy) | targets an undead minion |
| negate-aroma | Negate Aroma | AP | 2 | UTIL FIXHT | 5th | Missing | S | UTIL FIXHT |  | Core Rulebook (legacy) |  |
| noxious-vapors | Noxious Vapors | AP | 2 | BSAVE AREA TERRAIN | +1 | Missing | M | TERRAIN |  | Player Core 2 | concealment cloud for 1 round |
| object-reading | Object Reading | O | 2 | UTIL FIXHT | 2nd, 4th, 6th, 8th, 9th | Missing | S | UTIL FIXHT |  | Player Core 2 |  |
| penumbral-shroud | Penumbral Shroud | AO | 2 | SAVE EFFECT | - | Missing | M | EFFECT |  | Lost Omens Divine Mysteries | light one step lower for target |
| pest-form | Pest Form | AP | 2 | FORM FIXHT | 4th | Missing | L | FORM FIXHT |  | Player Core |  |
| pet-cache | Pet Cache | ADOP | 1 | UTIL | - | Missing | S | UTIL |  | Player Core |  |
| phantasmal-minion | Phantasmal Minion | AO | 3 | SUMMON SUSTAIN | - | Missing | L | SUMMON SUSTAIN |  | Player Core |  |
| phantom-pain | Phantom Pain | O | 2 | SAVE PERSIST COND | +1 | Missing | M | PERSIST COND | aberrant | Player Core |  |
| protection | Protection | DO | 2 | EFFECT FIXHT | 3rd | Missing | S | EFFECT FIXHT |  | Player Core |  |
| protector-tree | Protector Tree | P | 2 | OBJECT | +1 | Missing | L | OBJECT |  | Player Core 2 | tree with HP intercepts Strikes on adjacent allies |
| pummeling-rubble | Pummeling Rubble | AP | 2 | SAVE AREA FORCED | +1 | Missing | S | FORCED | elemental | Player Core |  |
| putrefy-food-and-drink | Putrefy Food and Drink | DP | 2 | UTIL FIXHT | 2nd, 3rd | Missing | S | UTIL FIXHT |  | #158: Sixty Feet Under (legacy) |  |
| quick-sort | Quick Sort | ADOP | 3 | UTIL FIXHT | 3rd, 5th | Missing | S | UTIL FIXHT |  | Secrets of Magic (legacy) |  |
| restyle | Restyle | ADOP | 1 minute | UTIL | - | Missing | S | UTIL |  | Secrets of Magic (legacy) |  |
| runic-body | Runic Body | ADOP | 2 | STRIKEMOD FIXHT | 6th, 9th | Missing | M | STRIKEMOD FIXHT |  | Player Core |  |
| runic-weapon | Runic Weapon | ADOP | 2 | STRIKEMOD FIXHT | 6th, 9th | Missing | M | STRIKEMOD FIXHT |  | Player Core |  |
| sacred-beasts | Sacred Beasts | DP | 2 | BSAVE AREA | +1 | Missing | S | - |  | Howl of the Wild | requires a deity; damage type from the deity animal |
| sanctuary | Sanctuary | DO | 2 | CONTROL | - | Missing | M | CONTROL |  | Player Core | attackers save each attack |
| schadenfreude | Schadenfreude | ADO | reaction | REACT SAVE EFFECT | - | Missing | M | REACT EFFECT |  | Player Core 2 | trigger: caster crit-fails a save |
| seashell-of-stolen-sound | Seashell of Stolen Sound | AOP | reaction | REACT UTIL | - | Missing | S | REACT UTIL |  | Secrets of Magic (legacy) |  |
| share-lore | Share Lore | AO | 1 minute | UTIL FIXHT | 3rd, 5th | Missing | S | UTIL FIXHT |  | Lost Omens Divine Mysteries |  |
| shattering-gem | Shattering Gem | AP | 2 | OBJECT BSAVE | +1 | Missing | L | OBJECT |  | Lost Omens Divine Mysteries | gem with 5 HP, flat check per Strike |
| shielded-arm | Shielded Arm | ADP | 2 | EFFECT | +2 | Missing | M | EFFECT |  | Rage of Elements | arm is a shield for Raise a Shield and Shield Block |
| shillelagh | Shillelagh | P | 2 | STRIKEMOD TRAIT | - | Missing | M | STRIKEMOD TRAIT |  | Core Rulebook (legacy) |  |
| shocking-grasp | Shocking Grasp | AP | 2 | ATK PERSIST TRAIT | +1 | Host preset | S | PERSIST TRAIT |  | Core Rulebook (legacy) | host lacks the metal rider; legacy CRB print |
| shockwave | Shockwave | AP | 2 | SAVE AREA AREAHT | +1 | Missing | S | AREAHT |  | Lost Omens Divine Mysteries | SuccessCondition off-guard, prone on failure, damage only on crit fail via DamageOn* |
| signal-skyrocket | Signal Skyrocket | AOP | 3 | SAVE AREA | +1 | Missing | S | - |  | Rage of Elements | harms only under a ceiling: needs a map flag; dazzled fail, blinded crit fail fit the condition slots |
| sleep | Sleep | AO | 2 | SAVE AREA COND FIXHT | 4th | Missing | M | COND FIXHT |  | Player Core | unconscious by degree, Perception to wake; 4th rank changes rules |
| snowball | Snowball | AP | 2 | ATK EFFECT | +1 | Missing | S | EFFECT |  | Lost Omens World Guide (legacy) |  |
| soothe | Soothe | O | 2 | HEAL EFFECT | +1 | Host preset | S | EFFECT |  | Player Core | host misses +2 status vs mental |
| spider-sting | Spider Sting | AP | 2 | AFFLICT | - | Missing | M | AFFLICT |  | Player Core |  |
| spirit-link | Spirit Link | DO | 2 | HEAL SUSTAIN | +1 | Missing | M | SUSTAIN |  | Player Core | HP transfer at caster turn start |
| summon-animal | Summon Animal | AP | 3 | SUMMON SUSTAIN | - | Missing | L | SUMMON SUSTAIN |  | Player Core |  |
| summon-construct | Summon Construct | A | 3 | SUMMON SUSTAIN | - | Missing | L | SUMMON SUSTAIN |  | Player Core |  |
| summon-fey | Summon Fey | OP | 3 | SUMMON SUSTAIN | - | Missing | L | SUMMON SUSTAIN |  | Player Core |  |
| summon-lesser-servitor | Summon Lesser Servitor | D | 3 | SUMMON SUSTAIN FIXHT | 2nd, 3rd, 4th | Missing | L | SUMMON SUSTAIN FIXHT |  | Player Core 2 |  |
| summon-plant-or-fungus | Summon Plant or Fungus | P | 3 | SUMMON SUSTAIN | - | Missing | L | SUMMON SUSTAIN |  | Player Core |  |
| summon-undead | Summon Undead | ADO | 3 | SUMMON SUSTAIN | - | Missing | L | SUMMON SUSTAIN |  | Player Core |  |
| sure-strike | Sure Strike | AO | 1 | FORTUNE | - | Missing | S | FORTUNE |  | Player Core |  |
| synchronize | Synchronize | ADOP | 2 | UTIL FIXHT | 2nd | Missing | S | UTIL FIXHT |  | Secrets of Magic (legacy) |  |
| tailwind | Tailwind | AP | 2 | EFFECT FIXHT | 2nd | Missing | S | EFFECT FIXHT | elemental | Player Core |  |
| temporary-tool | Temporary Tool | A | 1 minute | UTIL | - | Missing | S | UTIL |  | Lost Omens Divine Mysteries |  |
| tether | Tether | AP | 2 | SAVE COND OBJECT | +1 | Missing | L | COND OBJECT |  | Lost Omens Divine Mysteries | tethers with AC/HP, leash range |
| thicket-of-knives | Thicket of Knives | AO | 2 | EFFECT | - | Missing | M | EFFECT |  | Secrets of Magic (legacy) | Feint while untrained |
| thoughtful-gift | Thoughtful Gift | ADO | 1 | UTIL FIXHT | 3rd, 5th | Missing | S | UTIL FIXHT |  | Player Core 2 |  |
| thunderstrike | Thunderstrike | AP | 2 | BSAVE MULTIDMG TRAIT | +1 | Host preset | M | MULTIDMG TRAIT | elemental | Player Core | host is a 2d12 spell attack; pack is basic Reflex 1d12+1d4 |
| vanishing-tracks | Vanishing Tracks | P | 2 | UTIL FIXHT | 2nd, 4th | Missing | S | UTIL FIXHT |  | Player Core |  |
| ventriloquism | Ventriloquism | ADOP | 2 | UTIL FIXHT | 2nd | Missing | S | UTIL FIXHT |  | Player Core |  |
| wall-of-shrubs | Wall of Shrubs | AP | 3 | OBJECT TERRAIN FIXHT | 3rd, 5th | Missing | L | OBJECT TERRAIN FIXHT |  | Rage of Elements |  |
| weaken-earth | Weaken Earth | AP | 2 | SAVE WEAK | +2 | Missing | S | WEAK |  | Rage of Elements |  |
| weave-wood | Weave Wood | AP | 1 minute | UTIL | +1 | Missing | S | UTIL |  | Rage of Elements |  |
| wooden-fists | Wooden Fists | AP | 2 | STRIKEMOD FIXHT | 3rd, 7th, 9th | Missing | M | STRIKEMOD FIXHT |  | Rage of Elements |  |

The pack slug for Deja Vu is `déjà-vu`; the table strips the accents.

## 3. Exploration and utility spells

These 38 spells have no direct rule effect in a fight. Each still costs a slot and an action, so each needs a castable definition. The shared minimal piece is a Core `ExplorationSpellEffect` record: caster, target (creature, item or tile), spell id, rank, duration (minutes, hours, until daily preparations, unlimited) and a small typed payload. Casting adds a record to the party state; story, map and dialogue code query it. Spells with a cast time of 1 minute or longer are castable only outside an encounter. The host shows the record as a status chip with a hover.

| Spell | Proposed handling |
| --- | --- |
| Air Bubble | Reaction outside combat on a "can't breathe" hazard flag; in combat, record only. The effect waits on drowning or smoke rules. |
| Alarm | Area record on the map; a scripted ambush in that area loses surprise. |
| Ant Haul | Rule: +3 Bulk to the encumbered threshold, +6 maximum, as an EFFECT on the bulk limit. |
| Breadcrumbs | Record; the map marks visited tiles for the target. |
| Buoyant Bubbles | Record; water tiles do not sink the target once swim rules exist. |
| Carryall | Rule: +5 Bulk carried by a following platform; Sustain moves it. |
| Cleanse Cuisine | Record and inventory flag; removes poison from a food item. Wood gift for Flick's bloodline. |
| Create Water | Adds a "2 gallons of water" item that expires after 1 day. |
| Disguise Magic | Record on an item; read by any Detect Magic or Read Aura check. |
| Fashionista | Rule: +1 status bonus to Create a Diversion for 1 hour. |
| Fold Metal | Item state flag (folded); an unfold is the Dismiss action. |
| Foraging Friends | Adds a day of rations for four after 1 hour. |
| Helpful Steps | Tactical: a ladder object on a tile that removes the climb check to a ledge up to 40 feet. Needs OBJECT. |
| Illusory Disguise | Record; dialogue and stealth checks read it. Genie and hag gift. |
| Illusory Object | Tactical: a TERRAIN zone that blocks line of sight and is not solid. A creature that Seeks or touches it attempts a Will save vs spell DC; on a success the zone no longer blocks its sight. |
| Imprint Message | Record on an item; read by Object Reading. |
| Instant Pottery | Adds a clay item of up to light Bulk with a 1-hour expiry. |
| Invisible Item | Item flag: undetected; Seek can make it hidden. |
| Item Facade | Item flag; read by merchant or inspection checks. |
| Lock | Map object state: lock DC = max(spell DC, lock DC + 4). |
| Mending | Rule: restore 5 HP per rank to an item, may clear Broken. Needs item HP, which Core equipment may not track (not verified). |
| Message Rune | Map record with a trigger and message text. |
| Mindlink | Record only; story beat hook. |
| Negate Aroma | Record; scent-based Seek ignores the target. |
| Object Reading | Story hook: returns an authored line for tagged items, otherwise "nothing". |
| Pet Cache | Tactical: 1 action, the companion leaves the board and the turn order until Dismissed or 8 hours pass; it reappears adjacent. Uses `EncounterCompanions` unregister and register. |
| Putrefy Food and Drink | Item flag on food and water, including holy water. |
| Quick Sort | Record only. |
| Restyle | Cosmetic record on worn clothing. |
| Seashell of Stolen Sound | Reaction record that stores a line; replay later is a story hook. |
| Share Lore | Rule: up to 3 allies become trained in one of the caster's Lore skills for 10 minutes. |
| Synchronize | Record only. |
| Temporary Tool | Adds a simple tool item that expires after one use or 1 minute. |
| Thoughtful Gift | Tactical: 1 action, move a light item from the caster's hand to an ally within 120 feet (a potion mid-fight). Needs the held-item model the host `PickUpAction` uses. |
| Vanishing Tracks | Record: Track DC = max(DC + 4, spell DC). |
| Ventriloquism | Record; Create a Diversion and dialogue checks read it. |
| Weave Wood | Adds woven items (Hardness 2, 8 HP). |
| Gentle Landing | Tactical once falls exist: reaction, `FallDamageContext` takes no damage. |

Several "utility" spells have a rule effect (Ant Haul, Carryall, Fashionista, Share Lore, Lock, Vanishing Tracks). They need the EFFECT lane as well as a record.

## 4. Implementation batches

### Batch 0, shared infrastructure (lands first, one owner)

Owner files: `Pf2e.Core/Spellcasting/SpellDefinition.cs`, `SpellCostVariant.cs`, `SustainEffect.cs`, new `Spellcasting/Catalog/SpellCatalog.cs` and `Catalog/SpellSpec.cs`, `Actions/SpellAction.cs`, `Actions/SpellCastAction*.cs`, `Conditions/Condition.cs` (enum additions only), host `scripts/data/PresetSpells*.cs`.

1. Core catalog home. `SpellCatalog` is a static registry keyed by pack slug, split as `partial` files, one per batch (`SpellCatalog.Damage.cs`, `.Effects.cs`, `.Terrain.cs`, `.Summons.cs`, `.Utility.cs`). Batch 0 creates the empty partials and the one registration list, so later batches never touch a shared file. `DivineSpellCatalog` moves under it with its identities unchanged.
2. `SpellSpec` builder. A plain C# record (id, name, rank, traditions, traits, actions or variants, range kind, area, defense, damage partitions, heightening, effects per degree) that builds a `SpellCastAction` through `CreatePreparation`. Code-authored, no runtime JSON, which keeps the O04 decision.
3. Pack parity test in `Pf2e.Core.Tests/Rules/Spells/SpellCatalogParityTests.cs`: for every catalog spell, compare rank, traditions, action cost, range, area, save, damage dice and interval heightening with the pack JSON through `SpellImporter`. This would have caught the eight preset errors.
4. Definition extensions, all additive so Delve keeps building: a list of effects per degree (keeps the current single slot as the first entry); fixed-rank override table; persistent damage heightening; a second damage partition; per-variant overrides for conditions, push distance and per-shard damage; `SpellDuration.UntilDailyPreparations` handling on spell-applied conditions; a Dismiss action for spells with a recorded effect.
5. Host migration. `PresetSpells` becomes a thin adapter over `SpellCatalog` and keeps the existing ids as aliases (question 3). Fix the eight preset errors here, since the parity test fails until they are fixed.

### Batch 1, damage and save spells

Owns `SpellCatalog.Damage.cs`, tests `Rules/Spells/DamageSpellTests.cs`. Uses only existing conditions.

Acidic Burst, Admonishing Ray, Animal Allies, Breathe Fire, Briny Bolt, Chilling Spray (speed penalty through Batch 0 effects), Concordant Choir, Dehydrate, Dizzying Colors, Enfeeble, Fear, Flourishing Flora, Force Barrage, Grim Tendrils, Horizon Thunder Sphere, Phantom Pain, Sacred Beasts, Shocking Grasp, Shockwave, Signal Skyrocket, Sleep, Snowball, Thunderstrike, Befuddle, Goblin Pox, Spider Sting. Afflictions use the existing affliction context with enum values reserved in Batch 0.

### Batch 2, effects, auras and Strike modifiers

Owns `SpellCatalog.Effects.cs`, new `Conditions/SpellEffects/` definitions, new `RuleEvents/Features/Spells/` (aura providers, Strike riders, fortune), tests `Rules/Spells/EffectSpellTests.cs`.

Bless, Bane, Benediction, Malediction (aura plus Sustain growth, counteract each other), Protection, Mystic Armor, Fleet Step, Tailwind, Endure, Soothe (mental bonus), Runic Weapon, Runic Body, Shillelagh, Conductive Weapon, Echoing Weapon, Magic Stone, Infuse Vitality, Wooden Fists, Shielded Arm, Anticipate Peril, Thicket of Knives, Draw Ire, Penumbral Shroud, Sure Strike, Ill Omen, Juvenile Companion, Weaken Earth, Leaden Steps, Spirit Link, Sanctuary, Forced Mercy, plus the counteract check itself (only these four spells use it at rank 1).

### Batch 3, movement, terrain and created objects

Owns `SpellCatalog.Terrain.cs`, a new Core zone manager (`Grid/TileEffects/`) that fills the `TileEffectRules` delegates, a new `Actions/SpellCastAction.ForcedMovement.cs` partial that calls `ForcedMovementExecutor`, spell objects with AC and HP, and the host wiring in its encounter scope adapter. Tests `Rules/Spells/TerrainSpellTests.cs`.

Hydraulic Push, Pummeling Rubble, Gravitational Pull, Kinetic Ram, Buffeting Winds, Gust of Wind, Grease, Mud Pit, Noxious Vapors, Wall of Shrubs, Protector Tree, Shattering Gem, Tether, Jump, Hippocampus Retreat, Helpful Steps, Illusory Object.

### Batch 4, summons, control, reactions and forms

Owns `SpellCatalog.Summons.cs`, new `Spellcasting/Summoning/`, new `Actions/SpellReactions/`, AI hooks for forced action choice under `AI/`, tests `Rules/Spells/SummonControlTests.cs`.

Summon Animal, Summon Construct, Summon Fey, Summon Lesser Servitor, Summon Plant or Fungus, Summon Undead, Phantasmal Minion, Necromancer's Generosity, Animate Rope, Pest Form, Command, Charm, Deja Vu, Agitate, Liberating Command, Biting Words, Camel Spit (granted repeat action), Air Bubble, Curse of Recoil, Schadenfreude, Lose the Path, Interposing Earth, Seashell of Stolen Sound. Lose the Path and Interposing Earth also need Batch 3 zones and objects, so they land after Batch 3.

### Batch 5, exploration and utility

Owns `SpellCatalog.Utility.cs`, new `Spellcasting/Exploration/ExplorationSpellEffect.cs`, and the host out-of-combat cast surface. Tests `Rules/Spells/UtilitySpellTests.cs`. The 38 spells in section 3. Gentle Landing and Pet Cache touch combat and should be tested in an encounter too.

Batches 1 to 5 can run in parallel after Batch 0. The only ordering inside them is Batch 4's two reaction spells after Batch 3.

## 5. Open questions

1. Do you want the 26 pre-Remaster spells (Secrets of Magic, Core Rulebook, APG and others, marked "legacy") in scope, or only Remaster prints? Shocking Grasp is already in the game and is a legacy print.
2. Should spell definitions be hand-written C# in Core with a pack parity test (my proposal), or generated offline from the pack into C#? Runtime import was removed in O04.
3. Should catalog ids switch to pack slugs (`fear`) with the old `preset-*` ids as aliases, or keep the `preset-*` ids? I did not check whether save data stores spell ids.
4. Fixing the eight preset errors changes Prologue numbers (Thunderstrike, Enfeeble, Breathe Fire, Force Barrage). Should those fixes land in Batch 0, or wait for a balance pass?
5. Where can utility spells be cast in Ungilded: a camp or map screen between fights, or only through story events? This decides the Batch 5 host surface.
6. For summons, does the player pick the creature from the pack list at level -1 (and higher on heightening), or from a short authored list per spell?

## Not verified

- Reaction-spell triggers: I found `BaseAction.IsReaction` and feature reaction prompts but no spell trigger; I did not search every reaction path.
- Fortune on attack rolls, nonlethal damage in the spell pipeline, weakness from a condition, and item HP in Core equipment were not found by search. They may exist under other names.
- `StatType` was read only up to the ability scores, so Speed and skill targets for EFFECT are assumed.
- Lane assignment for each spell is from the description text, not from playing it. Spells marked M or L may hide more rules.
- The host's `FreeplaySpellbook`, `WayfarerCasting` and class presets were not checked for other rank-1 spell definitions beyond a name search.
- Spell counts depend on the pack checkout pinned at `Pf2eDataCommit`; I read the working tree.

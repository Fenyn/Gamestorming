# Sorcerer coverage, level 0

Audit date 2026-10-26. Source of truth is the bundled pack at `F:\dev\Pf2e.Core\Data\pf2e-source\packs\pf2e` (Player Core 2 Remaster). "Level 0" means everything a level-1 Sorcerer has before any class feat. Flick is a goblin elemental Sorcerer with the fire influence (assumed from Elemental Toss, Ignition, Breathe Fire and Fireball in `presets/BulwarkWayfarers.cs`).

Status words: **Missing** (nowhere), **Host-only** (Ungilded code, not Core), **Core partial**, **Core done**. Host paths are under `G:\Godot\Gamestorming\ungilded\scripts\`; Core paths are under `F:\dev\Pf2e.Core\Pf2e.Core\`.

## 1. Chassis (level 1)

| Feature | RAW (pack) | Status | Files | Gap |
| --- | --- | --- | --- | --- |
| HP, key, saves, perception | 6 HP/level, Cha key, Fort T, Ref T, Will E, Perception T | Host-only, correct | `presets/WayfarerClasses.Initial.cs` | Core has no Sorcerer `ClassDefinition`; host table matches the pack. |
| Weapons, armor | Simple and unarmed T, unarmored T | Host-only, correct | `presets/WayfarerClasses.Initial.cs` | None. |
| Skills | 2 + Int, plus 2 bloodline skills | Host partial | `WayfarerClasses.Initial.cs` (`extra = 2`) | Bloodline skills are not granted. Flick has Intimidation from the spec and lacks Nature. Core `SkillTrainingFeature`/`DualSkillTrainingFeature` can grant them. |
| Sorcerer Spellcasting | Spontaneous, tradition from bloodline, Cha, 3 rank-1 slots at L1, 4 at L2 | Host partial | `presets/WayfarerCasting.cs` | Tradition is hard-coded Primal. Slot formula matches the pack table through L6. Spell attack and DC proficiency go to expert at L7 (`WayfarerClasses.cs`), correct. |
| Spell Repertoire | 4 cantrips + 2 rank-1 spells, plus 1 gift cantrip and 1 gift rank-1 spell | Host partial | `WayfarerCasting.cs` (`CantripsKnown = 5`), `freeplay/FreeplaySpellbook.cs` | Counts match. Repertoire is modelled as one spell per slot, which equals the RAW count. Gift spells are not locked in and are filtered out when off-tradition (Ignition and Caustic Blast for divine bloodlines). |
| Heightening | Spontaneous casters heighten only to ranks they know (signature spells at L3 remove this) | Core over-permits (unverified in the cast path) | `CharacterComponents/Spellcasting.cs` `ConsumeLowestSlotAtOrAbove` | The comment says a spell casts at the consumed slot's rank, so Core treats every spell like a signature spell. This matters at L3. |
| Sorcerous Potency | Status bonus = spell rank to initial damage or healing of a spell cast from a slot; once per creature per spell | Host-only, approximate | `rules/NativeSpell.cs` `ModifyCastFormulas` | Adds an untyped flat to the shared formula, so it stacks with other status bonuses. Keyed on the class string "Sorcerer". Core has the hook (`SpellFormulaContext` on the rule bus) but the context has no "cast from slot" flag. |
| Bloodline | Choose one of the bloodlines; sets tradition, skills, gifts, focus spells, blood magic | Missing (label only) | `WayfarerClasses.Specialty` returns "Elemental bloodline" | No Core bloodline feature, no definition type, no picker, no save field. |
| Bloodline Spells (focus) | Initial bloodline spell, focus pool 1, max 3, refill on daily prep, Refocus 1 point | Host partial | `rules/WayfarerFeature.cs` (+1 max FP), `rules/ClassActions.cs`, `rules/ClassMagic.cs` | Focus pool is generic Core (`Spellcasting.IncrementMaxFocusPoints`, `ConsumeFocusPoint`, `RefillFocusPoints`). Core has no Refocus action. Host refills focus when a character is built (`PresetFreeplay.cs`, `WayfarerCasting.Configure`); the in-run cadence is unverified. |
| Elemental Toss | 1 action, 30 ft spell attack, 1d8 per rank, damage and trait by influence | Host-only, fire hard-coded | `rules/ClassActions.cs`, `rules/ClassMagic.cs`, `combat/ClassAi.cs`, `combat/SignatureAbilities.cs`, `data/ActionDetails.HostRules.cs`, `rules/SpellReach.cs` | Damage type fixed to fire. No element trait. Adds a concentrate trait the pack spell lacks. |
| Blood magic | After a bloodline focus spell or a gift spell from a slot, apply the bloodline's effect to self or one target (foe only on a hit or failed save) | Missing | none | No hook, no choice seam, no "is gift spell" tag. Extra damage of the spell's own type must combine before resistance, which Core spell damage cannot do (single `DamageType`, no components). |
| Gift cantrip (elemental fire) | Ignition | Host-only, wrong numbers | `data/PresetSpells.cs` | No melee d6 option, no crit persistent fire. |
| Gift rank-1 (elemental fire) | Breathe Fire | Host-only, wrong heighten | `data/PresetSpells.cs` | Heightens +1d6; pack says +2d6. |

## 2. Bloodlines

18 bloodline files (`bloodline-paragon.json` is the L19 feature, not a bloodline). 11 are Remaster (PC2 or Battlecry), 7 are legacy (marked L). Every piece below is **Missing** unless noted. "Gift r1" is the sorcerous gift rank-1 spell.

| Bloodline | Trad | Skills | Blood magic (pack) | Gift cantrip | Gift r1 | Initial focus spell | Sub-choice |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Aberrant | occult | Intim, Occult | Target -1 status Will, or self +2 status Will, 1 round | Daze (host) | Phantom Pain | Tentacular Limbs (L: reach for touch spells, extra-action reach) | none |
| Aesir | divine | Intim, Religion | Self +2 status Reflex, or target 1 electricity/rank | Shield | Mystic Armor | Barbed Spear (M: attack 1d8 piercing, clumsy 1) | none |
| Angelic | divine | Diplo, Religion | Self or target +1 status saves, 1 round | Light | Heal (Core) | Angelic Halo (M: aura, Heal +2x rank) | none |
| Demonic | divine | Intim, Religion | Target -1 status AC, or self +2 Intimidation | Caustic Blast (host, off-trad) | Fear (host) | Glutton's Jaws (M: attack 2d6, 1d4 temp HP) | none |
| Diabolic | divine | Decep, Religion | Target 1 fire/rank, or self +2 Deception | Ignition (host, off-trad) | Charm | Diabolic Edict (M, needs a game rule for "the task") | none |
| Draconic | by exemplar | Intim + exemplar skill | Self or target +1 status AC, 1 round | Shield | Fear (host) | Flurry of Claws (M: 2 attacks, 1d8 slashing + 1d4 by tradition) | Exemplar: arcane/force/Arcana, divine/spirit/Religion, occult/mental/Occultism, primal/fire/Nature |
| Elemental | primal | Intim, Nature | Self +2 Intimidation, or target 1 dmg/rank of influence type | by influence | by influence | Elemental Toss (host-only, fire only) | Influence (below) |
| Fey | primal | Decep, Nature | Self +2 Performance, or self concealed 1 round | Figment | Charm | Faerie Dust (M: 1-3 action burst, Will, no reactions) | none |
| Genie (L) | arcane | Arcana, Decep | Self +1 Deception, or target -1 Perception | Detect Magic | Illusory Disguise | Genie's Veil (M: reaction, concealment) | Genie type (5); changes r2/r5/r8 gifts only |
| Hag | occult | Decep, Occult | Retributive spite: 4 mental/rank (basic Will) to first damager, else temp HP | Daze (host) | Illusory Disguise | Jealous Hex (M: curse by highest attribute, repeat save) | none |
| Harrow (L) | occult | Occult, Perf | Self concealed 1 round | Detect Magic | Ill Omen | Unraveling Blast (M: Will, damage + off-guard/stunned) | none |
| Imperial | arcane | Arcana, Society | Self +1 status AC or +1 status saves until next turn | Detect Magic | Force Barrage (host, simplified) | Ancestral Memories (M: next spell attack +1 or foe -1 save) | none |
| Nymph (L) | primal | Diplo, Nature | Self +1 Diplomacy, or target -1 Will | Tangle Vine | Charm | Nymph's Token (S: ally +1 Perf/Will) | none |
| Phoenix (L) | primal | Diplo, Nature | Self or target temp HP = rank, or target fire = rank | Detect Magic | Breathe Fire (host) | Rejuvenating Flames (M: cone heals allies, burns foes) | none |
| Psychopomp (L) | divine | Intim, Religion | Self +2 Fort, or target 1/rank void (living) or vitality (undead) | Vitality Lash | Heal (Core) | Sepulchral Mask (L: aura damage each turn) | none |
| Shadow (L) | occult | Occult, Stealth | Self +1 Stealth, or target -1 Perception | Void Warp (host) | Grim Tendrils (host, wrong shape) | Dim the Light (L: reaction Hide, needs R11 hidden rules) | none |
| Undead | divine | Intim, Religion | Self temp HP = rank, or target 1 void/rank | Void Warp (host) | Harm (Core) | Undeath's Blessing (M: Heal/Harm treat target as undead) | none |
| Wyrmblessed (L) | divine | Intim, Religion | Self +1 Intimidation, or target -1 Will | Read Aura | Mystic Armor | Flurry of Claws (shared with Draconic) | Dragon type (20); damage type for later focus spells |

Elemental influence (pack ChoiceSet `elementalBloodline`):

| Influence | Toss and blood magic damage | Gift cantrip | Gift r1 | Gift r3 | Gift r6 |
| --- | --- | --- | --- | --- | --- |
| Air | slashing | Gale Blast | Tailwind | Wall of Wind | Chain Lightning |
| Earth | bludgeoning | Scatter Scree | Pummeling Rubble | Earthbind | Petrify |
| Fire (Flick) | fire | Ignition (host) | Breathe Fire (host) | Fireball (host) | Tree of Seasons |
| Metal | piercing | Electric Arc (host) | Thunderstrike (host, wrong shape) | Lightning Bolt (host) | Chain Lightning |
| Water | bludgeoning | Frostbite (host) | Hydraulic Push | Aqueous Orb | Scintillating Safeguard |
| Wood | bludgeoning | Tangle Vine | Cleanse Cuisine | Wall of Thorns | Tangling Creepers |

Shared elemental gifts: r2 Resist Energy, r4 Unfettered Movement, r5 Elemental Form, r7 Energy Aegis, r8 Earthquake, r9 Wrathful Storm.

Rank-1 gift spell status: Heal and Harm are Core done (`Spellcasting/DivineSpellCatalog.cs`). Host-only with errors: Fear (no primal tradition, no crit-fail fleeing, no heightened 5 targets), Breathe Fire (heighten +1d6, pack +2d6), Thunderstrike (host is a 2d12 spell attack; pack is basic Reflex 1d12 electricity + 1d4 sonic, 120 ft), Grim Tendrils (host rank 2 basic save; pack rank 1 non-basic Fort with persistent bleed), Force Barrage (fixed 2 shards; pack 1-3 actions). Missing: Phantom Pain, Mystic Armor, Charm, Tailwind, Pummeling Rubble, Hydraulic Push, Cleanse Cuisine, Illusory Disguise, Ill Omen.

## 3. Cantrips

Scope: the 49 common Remaster cantrips with a tradition, plus 11 common legacy cantrips (listed at the end). Every bloodline gift cantrip is in the 49. Bloodline focus spells are in section 2.

| Tradition | Remaster common | In host | In Core |
| --- | --- | --- | --- |
| Arcane | 41 | 9 | 0 |
| Divine | 25 | 4 | 0 |
| Occult | 27 | 5 | 0 |
| Primal | 34 | 8 | 0 |
| Total distinct | 49 | 11 | 0 |

Complexity: **S** fits the current `SpellDefinition` (one damage type, attack or basic save, at most one condition by degree), or is display-only. **M** needs a rider, a second damage type, forced movement, terrain, a timed bonus, or a target rule. **L** needs a new subsystem (Shield Block on a spell, illusions, lighting).

| Id | Traditions | Lane | Status | Size | Notes |
| --- | --- | --- | --- | --- | --- |
| caustic-blast | A P | basic save, 5 ft burst | Host (`UtilityCantrips.cs`) | S | Matches pack. |
| daze | A D O | basic Will | Host | S | Range 30, pack 60. Crit-fail stunned 1 missing. |
| divine-lance | D | spell attack | Host | S | Host 1d4 at 30 ft; pack 2d4 at 60 ft, sanctified. |
| electric-arc | A P | basic Reflex, 2 targets | Host | S | Host 1d4; pack 2d4. |
| frostbite | A P | basic Fort | Host | S | Range 30, pack 60. Crit-fail weakness 1 bludgeoning missing. |
| haunting-hymn | D O | basic Fort, cone | Host (`UtilityCantrips.cs`) | S | Matches pack. |
| ignition | A P | spell attack | Host | M | Melee d6 option and crit persistent fire missing. |
| needle-darts | A D O P | spell attack | Host | S | Host 1d4 at 30 ft; pack 3d4 at 60 ft, crit bleed. |
| telekinetic-projectile | A O | spell attack | Host | S | Damage type fixed to bludgeoning. |
| timber | A P | basic Reflex, line | Host (`UtilityCantrips.cs`) | S | Matches pack. |
| void-warp | A D O | basic Fort | Host (`UtilityCantrips.cs`) | S | Matches pack. |
| vitality-lash | D P | basic Fort, undead only | Missing | S | Crit-fail enfeebled 1. |
| scatter-scree | A P | basic Reflex, line | Missing | M | Difficult terrain 1 minute. |
| spout | A P | basic Reflex, cube | Missing | M | Crit-fail rider (unverified text). |
| gale-blast | A P | effect Fort, emanation | Missing | M | Push 5/10 ft. |
| puff-of-poison | A P | effect Fort | Missing | M | Persistent poison. |
| gouging-claw | A P | melee spell attack | Missing | M | Slashing or piercing, persistent bleed. |
| live-wire | A P | spell attack | Missing | M | Two damage types; failure still deals electricity. |
| phase-bolt | A O | spell attack | Missing | M | Ignores circumstance AC bonuses (unverified detail). |
| slashing-gust | A P | spell attack, 1-2 targets | Missing | M | Two targets need two free hands. |
| tangle-vine | A P | spell attack, effect | Missing | M | Immobilized, -10 ft, Escape vs spell DC. |
| guidance | D O P | buff | Missing | M | +1 status to one roll. |
| forbidding-ward | D O | buff, sustained | Missing | M | +1 AC and saves against one enemy. |
| rousing-splash | D P | temp HP | Missing | M | 1d4 temp HP, 10-minute immunity. |
| stabilize | D P | utility (dying) | Missing | M | Removes dying. |
| take-root | A P | buff | Missing | M | Shove and Trip resistance. |
| warp-step | A O | movement | Missing | M | +5 ft, Stride twice. |
| eat-fire | A O P | reaction | Missing | M | Fire resistance 5. |
| glass-shield | A P | shield | Missing | L | Raise a Shield and Shield Block. |
| shield | A D O | shield | Missing | L | Raise a Shield, Shield Block, hardness 5, 10-minute lockout. |
| figment | A O | illusion | Missing | L | Needs disbelief and Seek rules. |
| light | A D O P | light source | Missing | M | Needs a lighting hook if it should matter in combat. |
| bullhorn, deep-breath, detect-magic, detect-metal, draw-moisture, glamorize, illuminate, know-the-way, message, prestidigitation, read-aura, root-reading, sigil, summon-instrument, telekinetic-hand, time-sense, tremor-signs | various | exploration utility | Missing | S | 17 spells. S only if they stay display-only (open question 2). |

Legacy common cantrips (pack `remaster: false`), all Missing: acid-splash, approximate, ghost-sound, healing-plaster, infectious-enthusiasm, musical-accompaniment, protect-companion, ray-of-frost, read-the-air, tame, wash-your-luck.

## 4. Infrastructure gaps that block level 0

| Gap | Today | Needed |
| --- | --- | --- |
| Spell import | `Import/SpellImporter.cs` builds `ImportedSpell` DTOs only. Nothing converts them to `SpellDefinition`/`SpellCastAction` (`Core/CreatureFactory.cs` says the conversion is deferred). O04 removed the spell import from the host at startup. | A generic converter could cover S-size spells: action cost, range, area, attack or basic save, one damage formula and type, interval heightening. Degree effects, persistent damage, multi-type damage and riders are prose in the pack and need native code. Using the pack as a checker in a spike costs less than a converter. |
| Core spell catalog home | Spells live in host `data/PresetSpells.cs` and `data/UtilityCantrips.cs`; only Heal and Harm are in Core. | A Core registry by pack id (`Spellcasting/Catalog/`), with an `Ids/Create` shape like `BarbarianFeatCatalog`, so bloodlines can refer to gift and focus spells by id. |
| Bloodline definition | None. `WizardSchoolDefinition` + `WizardSchoolFeature` are the nearest precedent (initial focus spell, +1 FP, granted cantrips). | `BloodlineDefinition` (tradition, skills, gift ids by rank, focus spell ids, blood magic id) and a `SorcererBloodlineCatalog` with `Choices/Create`, like `BarbarianInstinctCatalog`. |
| Tradition from bloodline | `WayfarerCasting.Source` hard-codes Primal. | Bloodline sets `SpellcastingSource.Tradition`; Draconic takes it from the exemplar. |
| Gift spells | No tag; `FreeplaySpellbook` drops spells outside `PrimaryTradition`. | Mark repertoire entries granted by the bloodline, lock them, and allow off-tradition gifts. |
| Blood magic hook | None. `OnSpellEffectApplied` fires only on crit fail for feature handlers; `RaiseSpellResolved` carries `TargetResults` after resolution. | A Core interface called per target after the degree is known, with the cast's "focus or gift from slot" flag, and a pre-cast choice (self or target, which target in an area) through the existing target-choice seam. |
| Multi-component spell damage | `ApplyDamageToTarget` takes one formula and one `DamageType`; spells cannot add `BonusDamage`. | Additive damage components that combine with same-type damage before resistance. Blood magic (Elemental, Aesir, Diabolic, Undead, Psychopomp, Phoenix), Flurry of Claws, Live Wire and Thunderstrike need it. |
| Timed status effects | Host `WayfarerState.Buff`. Core has `ModifierStack` and `EncounterEffectSet` but no shared "until the start of your next turn" spell effect (Rogue rules have their own). | One Core helper for 1-round status bonuses and penalties; most blood magic effects use it. |
| Sorcerous Potency in Core | Host wrapper `NativeSpell`. | Core feature on `SpellFormulaContext` as a status bonus. The context needs an additive "consumed a slot" field. |
| Refocus | No Core action. `PrimalFocusFeature` is a marker waiting for one. | Out-of-combat refill policy for focus points between encounters (host decides cadence, Core owns the pool rule). |
| Widen Spell | `WidenSpellAction` sets `PendingWidenSpell`, which nothing reads, so it does nothing. Reach Spell works in Core. | Needed at the L1 feat pass, not level 0. |
| Picker and save | `FreeplayBuild` has `Instinct`/`InstinctChoice`; picker is `FreeplayDirector.Instincts.cs` + `FreeplayInstincts.cs`. | `Bloodline` and `BloodlineChoice` fields (System.Text.Json with `IncludeFields`, `freeplay/FreeplayProgress.cs`; old saves default to elemental/fire), a bloodline picker, and swapping the Wayfarer label for the Core feature in `WayfarerClasses.Build`. |
| Coverage spike | Fighter: `dev/SkillOutcomeSpike.FighterComplete.cs`; Barbarian: `dev/SkillOutcomeSpike.Barbarian*.cs` and `dev/FreeplaySpike.BarbarianCompletion.cs`. | A Sorcerer spike that walks every `bloodline-*.json` and checks the catalog has tradition, skills, gifts, focus spell and blood magic, and that each in-scope cantrip id resolves to a Core spell. |

## 5. Implementation batches

Each batch owns its files. Batch 1 must land first because it fixes the ids and interfaces the others use.

| Batch | Scope | Owns | Depends on |
| --- | --- | --- | --- |
| 1. Core chassis | `BloodlineDefinition`, `SorcererBloodlineCatalog` with data for all bloodlines (spells by id), `SorcererBloodlineFeature` (tradition, skills, focus spell, +1 FP), `SorcerousPotencyFeature`, blood magic interface and choice seam, Core spell registry API, additive `SpellFormulaContext` slot flag, spell damage components, 1-round effect helper. Tests. | New `Spellcasting/BloodlineDefinition.cs`, `Spellcasting/Catalog/SpellCatalog.cs`, `RuleEvents/Features/Sorcerer/*` (except `BloodMagic/`), `RuleEvents/Contexts/SpellFormulaContext.cs`, `Actions/SpellCastAction*.cs`, `Pf2e.Core.Tests/Sorcerer/Chassis*` | none |
| 2. Core cantrips | Port the 11 host cantrips with pack numbers, then the other combat cantrips (S and M), then Shield and Glass Shield. | `Spellcasting/Catalog/Cantrips*.cs`, `Actions/Spells/Cantrips/*`, `Pf2e.Core.Tests/Sorcerer/Cantrips*` | 1 |
| 3. Core bloodline spells | 17 initial focus spells, rank-1 gift spells (fix Fear, Breathe Fire, Thunderstrike, Grim Tendrils, Force Barrage; add the 9 missing), and the 18 blood magic effects. | `Spellcasting/Catalog/FocusSpells*.cs`, `Spellcasting/Catalog/GiftSpells*.cs`, `RuleEvents/Features/Sorcerer/BloodMagic/*`, `Pf2e.Core.Tests/Sorcerer/Bloodline*` | 1 |
| 4. Host rules wiring | `WayfarerClasses.Build` adds the Core bloodline feature; `WayfarerCasting` takes tradition from it; delete host Elemental Toss and host potency; `PresetSpells` and `UtilityCantrips` delegate ported ids to Core; Flick set to elemental/fire. | `presets/*`, `rules/ClassActions.cs`, `rules/ClassMagic.cs`, `rules/NativeSpell.cs`, `rules/SpellReach.cs`, `combat/ClassAi.cs`, `combat/SignatureAbilities.cs`, `data/*` | 1, 2, 3 |
| 5. Freeplay and spike | Bloodline picker, save fields, spellbook gift lock and off-tradition gifts, `FreeplayOptions.Sorcerer.cs` stub for L1 feats, Sorcerer coverage spike. | `freeplay/*`, `dev/SkillOutcomeSpike.Sorcerer*.cs`, `dev/FreeplaySpike.Sorcerer*.cs` | 1; can run beside 4 if 4 publishes the `WayfarerClasses.Build` bloodline parameter first |

Batches 2 and 3 can run in parallel after 1. Core changes stay additive; Delve uses `SpellCastAction` (`delve/.../PresetSpells.cs`, `SpellEntryFactory.cs`) and must still build after batch 1.

## 6. Progression through level 6

| Level | Class features (pack) | Choices | Spells |
| --- | --- | --- | --- |
| 1 | Bloodline, Bloodline Spells, Sorcerer Spellcasting, Spell Repertoire, Sorcerous Potency | Ancestry feat | 3 rank-1 slots; 5 cantrips; gift cantrip and r1 |
| 2 | none | Class feat, skill feat | 4 rank-1 slots |
| 3 | Signature Spells | General feat, skill increase | +3 rank-2 slots; gift r2 |
| 4 | none | Class feat, skill feat | 4/4 |
| 5 | Magical Fortitude (Fort expert; host bump present) | Ancestry feat, skill increase | +3 rank-3 slots; gift r3 |
| 6 | none | Class feat, skill feat | 4/4/4 |

Sorcerer class feats in the pack (trait `sorcerer`, legacy marked *): L1 8 (ancestral-blood-magic*, blessed-blood-sorcerer*, blood-rising, counterspell-spontaneous*, familiar, reach-spell, tap-into-blood, widen-spell); L2 6; L4 7; L6 9 (includes advanced-bloodline and steady-spellcasting). Core already has Reach Spell, Cantrip Expansion and Steady Spellcasting.

## 7. Open questions

1. Should the 7 legacy bloodlines (Genie, Harrow, Nymph, Phoenix, Psychopomp, Shadow, Wyrmblessed) and the 11 legacy cantrips be in scope, or only the 11 Remaster bloodlines and 49 Remaster cantrips?
2. Should the 17 exploration-only cantrips be selectable with no combat effect, or left out of the picker?
3. Several host spells have wrong numbers (Divine Lance, Electric Arc, Needle Darts, Daze, Frostbite, Fear, Breathe Fire, Thunderstrike, Grim Tendrils). Fixing them changes other heroes' spells and spike results. Fix them for everyone in batch 4, or only for the Sorcerer copies?

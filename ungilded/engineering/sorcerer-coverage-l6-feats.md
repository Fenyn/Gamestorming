# Sorcerer level-5/6 coverage audit

Audit date 2026-10-26. No code was changed. Hero: Flick, goblin, elemental bloodline (fire, primal, spontaneous). Flick's element is fire because the host's `elemental-toss` deals fire (`scripts/rules/ClassMagic.cs:22`).

Roots: pack `F:\dev\Pf2e.Core\Data\pf2e-source\packs\pf2e`, Core `F:\dev\Pf2e.Core\Pf2e.Core`, host `G:\Godot\Gamestorming\ungilded`.

## Source set

A scan of every pack feat at level 6 with the `sorcerer` trait found nine feats, which matches the expected list.

| Pack file | Name | Actions | Rarity | Prerequisite |
|---|---|---|---|---|
| `feats/class/sorcerer/level-6/advanced-bloodline.json` | Advanced Bloodline | passive | common | bloodline spell |
| `feats/class/sorcerer/level-6/diverting-vortex.json` | Diverting Vortex | 1 | common | none (requirement: last action cast a non-cantrip spell) |
| `feats/class/sorcerer/level-6/energetic-resonance.json` | Energetic Resonance | reaction | common | none |
| `feats/class/sorcerer/level-6/energy-ward.json` | Energy Ward | free, once per turn | common | none (requirement: last action cast a non-cantrip spell that dealt energy damage) |
| `feats/class/sorcerer/level-6/safeguard-spell.json` | Safeguard Spell | 1 (concentrate, spellshape) | common | none |
| `feats/class/sorcerer/level-6/spell-relay.json` | Spell Relay | reaction (concentrate) | common | none |
| `feats/class/shared-class-feats/level-6/detonating-spell.json` | Detonating Spell | 1 (concentrate, spellshape) | uncommon | none |
| `feats/class/shared-class-feats/level-6/divine-emissary.json` | Divine Emissary | passive | uncommon | a familiar; a good-aligned deity or patron (legacy alignment text in the pack) |
| `feats/class/shared-class-feats/level-6/steady-spellcasting.json` | Steady Spellcasting | passive | common | none |

Class features at levels 5 and 6 (`classes/sorcerer.json`): Magical Fortitude at 5. Nothing at 6 except the class feat and skill feat slots. Rank-3 slots arrive at 5 through the normal slot table.

## Current state in Core and host

- Core has no sorcerer class features, no bloodline identity, no blood magic and no familiar model (same finding as `sorcerer-coverage-l2-feats.md`).
- Spellshape state lives on `CharacterComponents/CombatState.cs:59-132`. Only Reach Spell is consumed by the cast pipeline (`Actions/SpellCastAction.cs:169-172`, `Utilities/ReachSpellRules.cs`). `PendingWidenSpell`, `PendingEnergyAblation` and `PendingOverwhelmingEnergy` are set by their actions and cleared at turn end, but nothing reads them. `EnergyAblationFeature.ActivateForCharacter` has no caller. The `SpellCastAction` header (lines 47-50) says the spellshape modifier bus was not ported. So Wizard's Widen Spell and Energy Ablation are inert today. This is a shared gap for Safeguard Spell and Detonating Spell.
- `ActionHistory` (`CharacterComponents/ActionHistory.cs`) records the last committed action, a skill result and a strike. It records no spell result (rank, cantrip, damage types). Diverting Vortex and Energy Ward need that.
- Resistance grants exist: `DefenseProfile.AddResistance(affinity, sourceKey)` / `RemoveResistance(type, sourceKey)`, used by `EnergyAblationFeature`.
- Damage reactions exist: `IDamageReaction` via `Core/ReactionManager.cs:262`. Spell damage reaches it (`Actions/SpellAction.cs:615-619`, `Cause = DamageCause.Spell`). Mitigation runs inside `Health.TakeDamage` after the reaction resolves (`Events/EncounterReactions.cs:60-76`, `CharacterComponents/Health.cs:242-272`), so a resistance added in `Execute` applies to the triggering instance. `DamageResult` carries no spell rank or source action.
- Disruption: `DisruptionContext` plus `SteadySpellcastingFeature` (`RuleEvents/Features/Druid/SteadySpellcastingFeature.cs`).
- Defender modifiers: `AttackRollContext` is published on the defender's bus with `AttackType`, `Weapon`, `SourceAction` and `DefenderModifiers` (`Utilities/AttackResolver.cs:158-175`, `Actions/SpellAction.cs:453-454`).
- Movement grants: `IEffectiveMovementSpeed` (`Utilities/MovementSpeedRules.cs`) can grant a climb, swim, burrow or fly speed from a feature. There is no PC take-off or altitude action. Only Jump sets `AltitudeFeet`. Shielded Stride's Fly mode moves at the current altitude.
- Counteract exists (`Utilities/CounteractCheck.cs`). None of these feats needs it.
- Core already has sustain (`Actions/SustainSpellAction.cs`, `CharacterComponents/SustainedSpellTracker.cs`), temporary immunity (`TemporaryImmunityRules`) and auras (`RuleEvents/Auras`). I found no persistent ground-area spell zone (unverified beyond a grep for zone/terrain names).
- Host: Flick casts through `Ungilded.Rules.NativeSpell : SpellCastAction` (`scripts/rules/NativeSpell.cs`), so Core cast-pipeline hooks reach Flick's spells. `NativeSpell.ModifyCastFormulas` adds +rank damage for sorcerer non-cantrip, non-focus spells. That is a host-owned rule (Dangerous Sorcery) and belongs to the level-1 audit. `elemental-toss` is a host-defined focus spell in `scripts/rules/ClassMagic.cs` and `ClassActions.cs:39`, also level-1 scope.
- Host option `steady-spellcasting-flick` at level 6 (`scripts/freeplay/FreeplayOptions.cs:149`). No other level-6 sorcerer option exists.

## Rows

Complexity: S = one feature or action on existing seams; M = one new seam or a cross-cutting hook; L = a new subsystem.

### Magical Fortitude (class feature, level 5)
- RAW: Fortitude proficiency becomes expert.
- Status: Done. Host authors the `ProficiencyProgressions` entry in a Core `ClassDefinition` (`scripts/presets/WayfarerClasses.cs:61`, `Bump(5, e, Fortitude)`); Core applies it. The data lives in the host, not in a Core sorcerer class definition.
- Hooks: none.
- Dependencies: none.
- Complexity: S (only if the class table moves into Core).
- Tests: level 4 Flick has trained Fortitude; level 5 has expert; Fortitude modifier rises by 2.

### Steady Spellcasting (`steady-spellcasting`)
- RAW: when a reaction would disrupt your spellcasting action, a DC 15 flat check prevents it.
- Status: Done in Core (`SteadySpellcastingFeature`). Host option `steady-spellcasting-flick`. Tracker R04 records the reaction-dispatch fix and duplicate-alias guard.
- Hooks: none new. Not in a Core catalog; the host builds it with `Mark(...)`.
- Dependencies: none.
- Complexity: S (catalog entry only).
- Tests: existing. Add to a sorcerer coverage spike: Reactive Strike crit on Flick's manipulate cast, roll 15 keeps the spell, roll 14 loses it; a Strike action is not protected.

### Advanced Bloodline (`advanced-bloodline`)
- RAW: gain your bloodline's advanced bloodline spell. Focus pool +1 (Remaster focus rule, max 3; the feat text omits it, verify in Player Core).
- Status: Missing. No bloodline model in Core.
- Hooks: a `SorcererBloodlineFeature` that stores the bloodline id (and element or exemplar), plus a table of initial/advanced/greater spells per bloodline. `AdvancedBloodlineFeature` follows `AdvancedSchoolSpellFeature` (grant spell, `IncrementMaxFocusPoints(1)`, revoke both).
- Dependencies: level 1 bloodline feature and initial bloodline spell (level-1 audit). Prerequisite check "has a bloodline spell".
- Complexity: S for the feat once the bloodline model exists. The spells are separate rows below.
- Tests: grant at 6 adds Elemental Motion and raises max focus from 1 to 2; revoke removes both; without a bloodline the feat fails its prerequisite.

### Advanced bloodline focus spells

All are rank 3 at level 6 (focus spells heighten to half level, rounded up). "Lane" says where the work lands.

| Bloodline | Spell (pack file under `spells/focus/`) | RAW summary | Lane | Complexity |
|---|---|---|---|---|
| Elemental (Flick) | Elemental Motion (`elemental-motion.json`) | 2 actions, 1 minute. Fire or air: fly Speed equal to Speed. Earth or metal: burrow 10 ft. Water: swim Speed and water breathing. Wood: climb Speed. Heightened 6th: +10 ft status to Speeds | Core effect feature implementing `IEffectiveMovementSpeed`, expiring with the spell. Fire needs PC flight (take-off, altitude, landing, fall at end like Gentle Landing) | L for fire/air (no PC flight); S for wood/water |
| Draconic, Wyrmblessed | Dragon Breath (`dragon-breath.json`) | 2 actions, 30-ft cone, 5d6 basic Reflex, type from exemplar. +2d6 per rank | Core data spell; damage type from bloodline exemplar | S |
| Aberrant | Aberrant Whispers (`aberrant-whispers.json`) | 1-3 actions, 5-ft emanation +5 ft per extra action, Will: stupefied 2 / confused; 1-minute immunity | Core data spell with action variants plus `TemporaryImmunityRules` | M |
| Aesir | Wings of the Valkyrie (`wings-of-the-valkyrie.json`) | Fly Speed for 3 rounds; Shove with spell attack, no free hand | PC flight plus a Shove variant | L |
| Angelic | Angelic Wings (`angelic-wings.json`) | Fly Speed for 3 rounds, 30-ft bright light | PC flight; light is presentation | L |
| Demonic | Swamp of Sloth (`swamp-of-sloth.json`) | 1-3 actions, burst at 120 ft, difficult terrain, 1d6 poison end of turn, 1 minute | Persistent ground zone (not found in Core) | L |
| Diabolic | Embrace the Pit (`embrace-the-pit.json`) | 1 action, 1 minute: resist fire 5, poison 5, physical 1 except silver | `DefenseProfile` source-tagged resistances; "except silver" needs a material bypass (unverified support) | S-M |
| Fey | Fey Disappearance (`fey-disappearance.json`) | 1 action: invisible until end of next turn, ignore natural difficult terrain; hostile action ends invisibility | Invisible condition exists (`ConditionDatabase`); "natural" terrain flag unverified | M |
| Genie | Heart's Desire (`hearts-desire.json`) | 2 actions, 60 ft, Will: stupefied 2 plus reaction penalty / no reactions / difficult terrain | Core data spell plus per-degree custom riders | M |
| Hag | Horrific Visage (`horrific-visage.json`) | 2 actions, 30-ft emanation, foes Will: frightened 1/2 | Core data spell | S |
| Harrow | Invoke the Harrow (`invoke-the-harrow.json`) | Draw a harrow card, suit boon or bane, Will | Bespoke Core action plus host card presentation | L |
| Imperial | Extend Blood Magic (`extend-blood-magic.json`) | Spellshape: next spell's blood magic lasts 1 more round | Needs blood magic and the spellshape seam | M |
| Nymph | Blinding Beauty (`blinding-beauty.json`) | 1 action, 30-ft cone, incapacitation, Will: dazzled / blinded / blinded 1 minute | Core data spell; incapacitation exists in `SpellAction` | S |
| Phoenix (uncommon) | Shroud of Flame (`shroud-of-flame.json`) | 10-ft emanation 3d6 fire on cast and first sustain each round; 3 fire to touching attackers | Sustain plus a touch-retaliation hook | M-L |
| Psychopomp | Spirit Veil (`spirit-veil.json`) | Concealed to all, hidden from undead, ends on hostile action | Conditions plus a creature-trait filter | M |
| Shadow | Steal Shadow (`steal-shadow.json`) | 60 ft, Fort: enfeebled 1; failure 3d4 void, sustain for 3d4 more | Core data spell plus sustain rider | M |
| Undead | Drain Life (`drain-life.json`) | 1 action, 30 ft, 3d4 void basic Fort, temp HP equal to damage taken (capped by remaining HP), 1 minute | Core data spell plus a post-damage temp-HP rider | S-M |
| Paragon | none | Paragon has no bloodline spells | n/a | n/a |

- Status: all Missing. Pack data exists; there is no import path to a castable focus spell for these (O04 dropped spell import, per tracker).
- Tests for Elemental Motion (fire): cast costs 2 actions and 1 Focus Point; fly Speed equals land Speed for 10 rounds; Flick can take off, Stride in the air, and lands safely when the spell ends; counts as fire trait; at level 11 the status bonus applies.

### Diverting Vortex (`diverting-vortex`)
- RAW: 1 action. Requirement: your most recent action was to cast a non-cantrip spell. +1 status bonus to AC against ranged weapon attacks and physical ranged unarmed attacks until the start of your next turn.
- Status: Missing.
- Hooks: a spell record in `ActionHistory` (rank, cantrip, focus, damage types dealt). A feature handler on `AttackRollContext` (defender bus) that adds `ModifierType.Status, +1` to `DefenderModifiers` when `AttackType` is ranged and the attack is a weapon or a physical creature strike, not a spell attack. Expiry on the owner's next turn start.
- Dependencies: none from earlier levels.
- Complexity: S once the spell record exists.
- Tests: after a rank-1 spell, the action is available; after a cantrip or a Stride, it is not; an arrow Strike sees +1 AC; a melee Strike and a spell attack do not; a status AC bonus from another source does not stack; it ends at Flick's next turn.

### Energetic Resonance (`energetic-resonance`)
- RAW: reaction. Trigger: you would take acid, cold, electricity, fire or sonic damage from a spell. Requirement: an unexpended slot of rank at least the triggering spell's rank. Expend one such slot and gain resistance to one of the triggering damage types equal to twice the expended slot's rank.
- Status: Missing.
- Hooks: an `IDamageReaction` feature. `DamageResult` needs the triggering spell's rank (additive field, for example `SourceSpellRank`, set in `SpellAction` where `Cause = DamageCause.Spell`). Slot choice uses `Spellcasting.HasSlotsAvailableAtOrAbove` / `ConsumeSlot(rank)`; the player picks which rank, AI picks the lowest qualifying. Resistance through `DefenseProfile.AddResistance` with a source key. Duration is not stated; treat it as that instance only and remove after `TakeDamage` (verify against Foundry or a ruling).
- Dependencies: none.
- Complexity: M (slot-choice prompt, new `DamageResult` field, instance-scoped resistance removal).
- Tests: enemy rank-2 fire spell, Flick spends a rank-2 slot, resistance 4 applies to that damage; with only rank-1 slots left the reaction is not offered; physical spell damage does not trigger; a Strike with fire damage does not trigger; with two energy types the player chooses one; the resistance does not persist to the next hit; reaction is spent.

### Energy Ward (`energy-ward`)
- RAW: free action, once per turn. Requirement: your most recent action was to cast a non-cantrip spell that dealt energy damage. Until the start of your next turn, resistance to one energy type (acid, cold, electricity, fire, force, sonic, vitality, void) equal to 4 + the spell's rank.
- Status: Missing. `EnergyAblationFeature` is the nearest pattern but is itself unwired.
- Hooks: the `ActionHistory` spell record (rank and energy types dealt; "dealt" means damage landed, verify whether a full miss qualifies). Free action granting `DefenseProfile` resistance with expiry at the owner's next turn start. The pack text says "one type of energy", which reads as any of the listed types (verify).
- Dependencies: none.
- Complexity: S once the spell record exists.
- Tests: rank-3 fire spell that damages, then Energy Ward gives fire resistance 7; after a cantrip it is unavailable; after a non-damaging spell it is unavailable; a second use the same turn is refused; ends at next turn start; a Stride in between makes it unavailable.

### Safeguard Spell (`safeguard-spell`)
- RAW: 1 action, spellshape. If the next action is to Cast a Spell with an area, you are not affected even inside the area.
- Status: Missing. Pending-spellshape flags exist but the cast pipeline reads only Reach Spell.
- Hooks: a pending flag tied to the action sequence (copy the Reach Spell pattern: armed state, consumed by the next committed action, preserved on a rejected cast). In area resolution (`BuildSelfCenteredResult` and the ranged-area path) remove the caster from `AffectedCharacters`. One spellshape per spell (verify Core does not enforce this today).
- Dependencies: the shared spellshape seam (see below).
- Complexity: S-M.
- Tests: Flick in his own fireball burst takes no damage, allies do; a single-target spell consumes the flag with no effect; a Stride consumes it; a rejected cast keeps it; it expires at turn end.

### Detonating Spell (`detonating-spell`, uncommon)
- RAW: 1 action, spellshape. If the next action casts a damaging single-target spell and it damages the target, adjacent creatures (not the target) take splash damage equal to the spell's rank, same damage type.
- Status: Missing.
- Hooks: the spellshape seam; a post-damage hook on the single target that checks damage after mitigation was above zero (verify whether temp-HP absorption counts, as for Intimidating Strike); then one `DamageResult` per adjacent creature with `Cause = DamageCause.Splash`. `ThrowBombAction` splash code is a reference but it is bomb-specific.
- Dependencies: spellshape seam. Uncommon access needs a host decision.
- Complexity: M.
- Tests: rank-3 spell hits, two adjacent creatures (one ally) take 3; the target does not take splash; a miss or fully resisted hit gives no splash; an area spell is not eligible; multi-type damage uses which type (open question).

### Spell Relay (`spell-relay`)
- RAW: reaction. Trigger: an ally Casts a Spell and you are within that spell's range. The ally may use your space as the origin, measuring range and cover from you.
- Status: Missing.
- Hooks: a new reaction trigger on an ally's spell cast before targeting (no existing seam; `IActionReaction` is enemy manipulate/ranged). An origin override in `ReachSpellRules.IsWithinRange` and in line-of-effect and cover checks for the cast. Host target picker must preview from the relay's space.
- Dependencies: none. Interacts with Reach Spell (range from relay plus 30 ft, verify).
- Complexity: L.
- Tests: ally Fenwick out of range of a goblin, Flick within range of both; relay accepted, cast resolves from Flick's space; cover measured from Flick; Flick's reaction is spent; Flick outside Fenwick's range sees no prompt; a burst centered on a point measures from Flick; a self-emanation is unchanged (verify).

### Divine Emissary (`divine-emissary`, uncommon)
- RAW: your familiar can take one extra ability from Erudite, Luminous, Medic, Radiant.
- Status: Missing. No familiar model in Core.
- Hooks: familiar system (out of scope).
- Dependencies: a familiar (level-1 or level-2 feat), deity or patron; the alignment prerequisite is pre-Remaster text.
- Complexity: L (blocked).
- Tests: deferred.

## Shared infrastructure

| Need | Exists? | Used by |
|---|---|---|
| Spellshape seam: arm, consume on next committed action, read in cast pipeline | Partial. Reach Spell only; Widen, Energy Ablation, Overwhelming Energy are inert | Safeguard, Detonating, Extend Blood Magic; also repairs Wizard feats |
| Spell result on `ActionHistory` (rank, cantrip, focus, damage types landed) | No | Diverting Vortex, Energy Ward |
| `DamageResult.SourceSpellRank` or source spell reference | No | Energetic Resonance |
| Source-tagged resistance with timed or instance expiry | Yes (`DefenseProfile`); expiry is hand-rolled per feature | Energy Ward, Energetic Resonance, Embrace the Pit |
| Status AC bonus by attack kind | Seam exists (`AttackRollContext.DefenderModifiers`) | Diverting Vortex |
| Self damage reaction | Yes (`IDamageReaction`) | Energetic Resonance |
| Ally-cast reaction trigger and cast-origin override | No | Spell Relay |
| Bloodline identity and spell table | No | Advanced Bloodline, all advanced spells, blood magic |
| Focus spell from pack data | No (spell import dropped) | All advanced spells |
| PC flight (take off, altitude, land) | No | Elemental Motion (fire, air), both wings spells |
| Persistent ground zone | Not found | Swamp of Sloth |
| Familiar | No | Divine Emissary |
| Counteract | Yes | Not needed here |
| Sorcerer feat catalog in Core | No (`BarbarianFeatCatalog` is the pattern) | All |

## Parallel batches

Each batch owns its files. Core files are listed first; host files after.

1. Batch A, spellshape seam (Core). Owns `CharacterComponents/CombatState.cs` spellshape section, a new `Utilities/SpellshapeRules.cs`, `Actions/SpellCastAction.cs` area resolution. Adds Safeguard Spell and Detonating Spell actions and features. Optionally wires Widen and Energy Ablation (ask first; it changes Fenwick). No dependencies.
2. Batch B, spell result record (Core). Owns `CharacterComponents/ActionHistory.cs`, the spell-completion write in `Actions/SpellAction.cs`, `Data/DamageResult.cs` (new field). Then Diverting Vortex, Energy Ward, Energetic Resonance in new feature files. Must not edit `SpellCastAction.cs` area code (Batch A). Coordinate: both batches touch the spell pipeline; land A's `SpellCastAction` edits and B's `SpellAction` edits in different files.
3. Batch C, bloodline model and Advanced Bloodline (Core). Owns new `RuleEvents/Features/Sorcerer/` files and the bloodline table. Depends on the level-1 audit's bloodline work; do not start until that owner lands the bloodline feature, or merge the two.
4. Batch D, Elemental Motion (Core). Owns a new focus spell action and an `IEffectiveMovementSpeed` effect. Fire needs PC flight, which is its own L item touching movement and grid files; split flight into its own owner.
5. Batch E, Spell Relay (Core plus host targeting). Owns `Core/ReactionManager.cs` ally-cast trigger, `Utilities/ReachSpellRules.cs` origin override, host picker files. Conflicts with Batch A if both touch range code; sequence after A.
6. Batch F, host wiring. Owns `scripts/freeplay/FreeplayOptions.Sorcerer.cs` (new, mirroring `FreeplayOptions.Barbarian.cs`), `scripts/data/ActionDetails.Options.cs` rows, and a new `scripts/dev/SkillOutcomeSpike.SorcererLevelSix.cs`. Moves `steady-spellcasting-flick` into the sorcerer file. Depends on A to E for each option it exposes. Core gets `RuleEvents/Features/SorcererFeatCatalog.cs`; whoever lands first creates it, later batches append (conflict risk with the level-1/2/4 audits' batches).

Other bloodlines' advanced spells are deferred unless the user wants every bloodline supported now.

## Open questions

- Do you want all 17 advanced bloodline spells, or only Elemental Motion for Flick now?
- Elemental Motion for fire grants flight. Should this batch build PC flight, or should Flick's version ship later?
- Batch A can wire Widen Spell and Energy Ablation for Fenwick at the same time. They are inert today. Should that happen here?
- Are uncommon feats (Detonating Spell, Divine Emissary) offered to Flick?
- Energetic Resonance: should the resistance last for that one damage instance or for the rest of the triggering spell (all its damage to Flick)? The text gives no duration.
- Detonating Spell with a spell that deals two damage types: which type does the splash use?

## Unverified claims

- Focus pool +1 from Advanced Bloodline is from the Remaster focus-spell rule, not the feat text.
- Energy Ward allowing any energy type, and whether a spell that missed everyone "dealt energy damage".
- Embrace the Pit's silver bypass support in `DefenseProfile`.
- "Natural difficult terrain" flag for Fey Disappearance.
- No persistent ground zone in Core (grep only).
- Spell Relay plus Reach Spell stacking.

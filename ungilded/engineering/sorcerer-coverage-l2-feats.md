# Sorcerer level-2 feat coverage audit

Audit date 2026-10-26. No code was changed. Hero: Flick, goblin, elemental bloodline (primal, spontaneous).

## Source set

A scan of every pack feat at level 2 with the `sorcerer` trait found six feats, which matches the expected list.

| Pack file | Name | Actions | Prerequisite |
|---|---|---|---|
| `feats/class/sorcerer/level-2/anoint-ally.json` | Anoint Ally | 1 (manipulate) | none |
| `feats/class/sorcerer/level-2/bleed-out.json` | Bleed Out | 1 (attack) | none in the field. Requirement is in the text |
| `feats/class/sorcerer/level-2/entreat-with-forebears.json` | Entreat with Forebears | passive | a bloodline that corresponds with a creature trait |
| `feats/class/sorcerer/level-2/propelling-sorcery.json` | Propelling Sorcery | passive (adds a blood magic option) | none |
| `feats/class/shared-class-feats/level-2/cantrip-expansion.json` | Cantrip Expansion | passive | none |
| `feats/class/shared-class-feats/level-2/enhanced-familiar.json` | Enhanced Familiar | passive | a familiar |

Pack root: `F:\dev\Pf2e.Core\Data\pf2e-source\packs\pf2e`.

## Current state in Core and host

- Core has no sorcerer class features. A search of `Pf2e.Core` for `sorcerer`, `blood magic`, `bloodline` and `familiar` finds only tradition and progression enums, the `CantripExpansionFeature`, and the marker `AnimalAccompliceFeature` (its comment says the familiar system is not implemented).
- There is no blood magic trigger, no bloodline identity on a character, no "spell granted by bloodline" tag on spells, and no familiar model.
- The host knows Flick as "Elemental bloodline" only as a label (`scripts/presets/WayfarerClasses.cs:21`). `ClassAi.cs:22` lists `elemental-toss` as the sorcerer signature.
- Flick's roster track is `cantrip-expansion` at 2, `steady-spellcasting` at 6 and `reach-spell` at 10 (`scripts/presets/RosterFeats.cs:37`).

## Feat rows

### Cantrip Expansion (`cantrip-expansion`)
- RAW: a spontaneous caster adds two cantrips from their spell list to the repertoire.
- Status: **Core done.** `F:\dev\Pf2e.Core\Pf2e.Core\RuleEvents\Features\CantripExpansionFeature.cs` owns the capacity bonus, tradition and cantrip validation, the repertoire grant and revocation. Four tests are in `Pf2e.Core.Tests/Rules/CentralizedFeatTests.cs:236-311`. The host wires it through `RosterFeats.cs:60` with `FeatCantrips.Choices`. Flick's fixed picks are `feat-timber` and `feat-caustic-blast` (`scripts/presets/FeatCantrips.cs:31`). It is in `StarterUnlocks` (`FreeplayOptions.cs:30`).
- Hooks needed: none.
- Dependencies: the level-0 spell repertoire source must stay at `SourceIndex` 0 for Flick. If the level-0 work adds a second spellcasting source (a bloodline focus source, for example) ahead of the repertoire, the index must be checked.
- Complexity: S (verification only).
- Gaps: the picks are authored, not player-chosen. I found no spike check that names Flick's two cantrips. Generic FreeplaySpike checks may cover it (unverified).
- Tests: Flick at level 2 has repertoire cantrips +2 and both IDs present. Revoking leaves the base cantrips. A non-primal cantrip is rejected (already covered in Core).

### Entreat with Forebears (`entreat-with-forebears`)
- RAW: +1 circumstance to Diplomacy, Deception and Intimidation when interacting with creatures that have your bloodline's trait, and +1 circumstance to Perception and saving throws against such creatures.
- Status: **Missing.**
- Hooks needed: one `CharacterFeature` with three handlers, following `RuleEvents/Features/Ancestry/FeyFellowshipFeature.cs`.
  - `SkillCheckContext`: `Actor == owner`, `Skill` in Diplomacy/Deception/Intimidation, `Reactor` has the trait, then `Modifiers.Add(Circumstance, 1)`.
  - `PerceptionCheckContext`: `Actor == owner`, `Subject` has the trait. The DC case also needs care. When an elemental creature rolls Stealth or Deception against Flick's Perception DC, the bonus belongs on the DC side. That probably means a `SkillCheckContext` handler with `Reactor == owner` adding to `DCModifiers` (unverified that every Core Stealth/Feint/Lie path sets `Reactor`).
  - `SavingThrowContext`: `Saver == owner`, `Source` has the trait.
  - The trait comes from a constructor argument or from the bloodline, never hard-coded.
- Dependencies: level-0 bloodline identity, which maps bloodline to creature trait (elemental to `TraitIds.Elemental`). The feat can ship first with the trait passed by the host. The prerequisite needs the bloodline-to-trait map, and it can go in a `FeatAccess` restriction.
- Complexity: S.
- Tests: +1 on Intimidation against an elemental, none against a goblin. +1 on a Reflex save against an elemental's spell and none against a non-elemental's. +1 to Flick's Perception DC against an elemental's Stealth. It stacks with a status bonus but not with a second circumstance bonus. Revocation removes all three handlers. The prerequisite fails for a bloodline with no trait.

### Propelling Sorcery (`propelling-sorcery`)
- RAW: adds a blood magic option. You Step as a free action, or you move the target 5 feet in a direction of your choice.
- Status: **Missing.**
- Hooks needed:
  - The blood magic option registry (shared). This feature registers one option next to the bloodline's own option (Elemental Fury).
  - Step branch: the subordinate Step through `Actions/StepAction.cs` legality, the same way Parting Shot uses `GetStepDestinations` (`Actions/PartingShotAction.cs:21`). No action payment, and Step's own movement reactions still apply.
  - Push branch: one square through `ForcedMovementExecutor.ExecuteAsync` (as used in `Actions/FighterLevelTwoActions.cs:81`), with a direction choice and no save. A new `ForcedMovementCause` value may be needed (unverified).
  - The host needs a destination or direction picker. The forced-movement destination input already exists from the Fighter passes.
- Dependencies: level-0 blood magic (trigger, choice of effect, "target" meaning a target of the spell). Level-20 Blood Sovereignty "second blood magic" is out of scope here but the registry should allow two picks.
- Complexity: M (S once the registry exists).
- Tests: casting a bloodline spell offers Elemental Fury and Propelling Sorcery. The Step branch moves Flick 5 feet with no action spent. The push branch moves a spell target 5 feet in the chosen direction, is blocked by walls and occupied squares, and deals no collision damage. A non-target creature cannot be pushed. Revocation removes the option.

### Anoint Ally (`anoint-ally`)
- RAW: 1 action, manipulate. Put a blood rune on an adjacent ally for 1 minute. When you would gain a blood magic effect, you can forgo it and grant it to that ally. Only one ally at a time, and a new rune ends the old one.
- Status: **Missing.**
- Hooks needed:
  - A `BaseAction` (adjacent willing ally, manipulate trait, so manipulate reactions apply).
  - Caster-owned rune state with a 10-round lifetime. It moves to a new ally on reuse and ends on the ally's death (unverified RAW) or on encounter end.
  - A redirect step in blood magic dispatch, so that after the option is chosen the caster may pick the anointed ally as the recipient. Effects worded "you" (Elemental Fury's +2 status Intimidation, Propelling Sorcery's free Step) go to the ally.
  - Host: a prompt "Grant to <ally>?" at blood magic time and a rune marker on the ally.
- Dependencies: level-0 blood magic dispatch. It must expose the recipient as a parameter and not assume the caster.
- Complexity: M.
- Tests: the rune only lands on an adjacent ally. A second rune moves it. The rune expires after 10 rounds. With the rune, Elemental Fury's Intimidation bonus goes to the ally and not Flick. Propelling Sorcery's Step moves the ally. Declining keeps the effect on Flick. Revocation clears the rune.

### Bleed Out (`bleed-out`)
- RAW: 1 action, attack. Requirement: your most recent action was to cast a non-cantrip spell that granted you a blood magic effect. Make a ranged spell attack against AC of a target within 60 feet. It deals persistent bleed damage equal to the rank of that spell.
- Status: **Missing.**
- Hooks needed:
  - Record the last blood-magic cast on `CombatState`, keyed to the action sequence the way `LastActionRaisedShield` is (`CharacterComponents/CombatState.cs:23-29`). `ActionHistory.Commit` (`CharacterComponents/ActionHistory.cs`) already tracks the last committed action and can hold the spell and its rank.
  - A spell attack roll made by a non-spell action. `SpellAction` rolls through `StatsCalculator.CalculateSpellAttack(caster, this)` and publishes `AttackRollContext` with `AttackType.Spell` (`Actions/SpellAction.cs:440-455`). Bleed Out needs the same flow (concealment, ranged-attack protection, MAP, defense reactions) without a `SpellAction`. A shared helper may need extracting, or an overload that takes the spellcasting source (unverified whether one exists).
  - Persistent bleed through `Condition.PersistentDamage` with a flat `DiceFormula(0,0,rank)` (pattern in `Actions/FormFollowUpStrikeAction.cs:52`).
  - The attack trait applies MAP after the roll.
- Dependencies: level-0 blood magic trigger, which must record "granted you a blood magic effect", and the slot cast's rank (heightened rank). Interaction with Anoint Ally is an open question below.
- Complexity: M.
- Tests: not offered after a cantrip, after a cast with no blood magic, or after another action in between. Offered right after a rank-1 bloodline spell. A hit applies persistent bleed 1. A rank-2 heighten applies bleed 2. Range 60 feet is enforced. MAP rises after use. Bleed immunity blocks it. Concealment flat check applies.

### Enhanced Familiar (`enhanced-familiar`)
- RAW: choose four familiar or master abilities each day instead of two.
- Status: **Missing**, and blocked because Core has no familiar.
- Hooks needed: a familiar model (minion creature, daily ability picks, master abilities). After that the feat is one capacity override from 2 to 4.
- Dependencies: the level-1 `familiar` feat (`feats/class/shared-class-feats/level-1/familiar.json`), which is in the level-1 audit's scope. Flick has no familiar on the roster.
- Complexity: S for the feat. L for the familiar system it needs.
- Tests: prerequisite fails without a familiar. With a familiar, the daily pick limit is 4. Revocation drops picks above 2.

## Shared infrastructure

| Need | In Core now? | Used by |
|---|---|---|
| Bloodline identity on the character (bloodline id, tradition, creature trait, blood magic option, granted spells) | No | Entreat, Propelling, Anoint, Bleed Out |
| Blood magic trigger: casting a bloodline focus spell or a sorcerous-gift spell from a slot raises one event with caster, spell, rank and targets | No. `SpellCastAction` raises `SpellCasted(caster)` only (`Core/EncounterEvents.Notifications.cs:34`), with no spell or rank | Propelling, Anoint, Bleed Out |
| Blood magic option registry plus choice prompt, with the recipient as a parameter | No | Propelling, Anoint |
| "Last action granted blood magic" record tied to the action sequence | Partly. `ActionHistory` and the action sequence exist | Bleed Out |
| Spell attack roll from a non-spell action | No (unverified). The roll is inside `SpellAction` | Bleed Out |
| Subordinate free Step | Yes (Parting Shot, Farabellus Flip) | Propelling |
| One-square forced movement with direction choice | Yes (`ForcedMovementExecutor`) | Propelling |
| Persistent bleed condition | Yes | Bleed Out |
| Trait-gated circumstance bonus on skill, Perception and save contexts | Yes (contexts exist, Fey Fellowship pattern) | Entreat |
| Familiar | No | Enhanced Familiar |

The first three rows belong to the level-0 audit (`sorcerer-coverage.md`). Level-2 work should consume them and not define its own.

## Parallel batches

New Core files would follow the Barbarian layout: `RuleEvents/Features/Sorcerer/` and `Actions/Sorcerer*`, with a `SorcererFeatCatalog.cs` next to `BarbarianFeatCatalog.cs`.

| Batch | Files owned | Depends on | Feats |
|---|---|---|---|
| A | Core `RuleEvents/Features/Sorcerer/EntreatWithForebearsFeature.cs`, its tests | none (trait passed in). The prerequisite waits for the level-0 bloodline record | Entreat |
| B | Host verification only: a Flick check in a new `scripts/dev/SkillOutcomeSpike.SorcererLevelTwo.cs` | none | Cantrip Expansion |
| C | Core `Actions/BleedOutAction.cs`, a spell-attack helper (new file, for example `Utilities/SpellAttackRoller.cs`) and tests | level-0 blood magic trigger and last-cast record | Bleed Out |
| D | Core `RuleEvents/Features/Sorcerer/PropellingSorceryFeature.cs`, `Actions/AnointAllyAction.cs`, `RuleEvents/Features/Sorcerer/AnointAllyFeature.cs` and tests | level-0 blood magic registry and recipient parameter | Propelling, Anoint |
| E (last, one owner) | `SorcererFeatCatalog.cs`, `FeatAccess` entries, host `scripts/freeplay/FreeplayOptions.Sorcerer.cs`, `RosterFeats.cs` lines, `StarterUnlocks`, the blood magic prompt UI, and a pack-index completeness check modelled on `SkillOutcomeSpike.FighterComplete.cs` | A to D | all |
| F (deferred) | familiar system | level-1 Familiar | Enhanced Familiar |

A and B can start now. C and D wait for the level-0 blood magic work. D's two feats share the registry, so one owner should take both. E touches the shared catalog and host option files, so one agent should take it after the level-1, level-4 and level-6 agents agree who owns `SorcererFeatCatalog.cs` and `FreeplayOptions.Sorcerer.cs`.

## Open questions

1. Anoint Ally and Bleed Out: if Flick gives the blood magic effect to the anointed ally, does the cast still "grant you a blood magic effect" for Bleed Out? A strict reading says no. This decides whether the last-cast record stores "triggered" or "received".
2. Anoint Ally and target-worded effects: Elemental Fury's damage branch and Propelling Sorcery's push branch target a creature, not "you". Do they pass to the ally unchanged (nothing happens), or does the ally pick the target? I assumed only the "you" effects move.
3. Entreat for an elemental bloodline: does it apply only to the `elemental` trait, or also to creatures with Flick's element trait (fire, earth and so on)? The GM decides at the table, and freeplay needs a fixed rule.
4. Bleed Out on a critical hit: decided 2026-10-26. The text has no critical clause and Bleed Out is not a Strike, so a critical hit deals the same bleed as a hit (Player Core 2 pg. 153).
5. Anoint Ally's 1-minute rune: should it end at encounter end, or carry into the next freeplay encounter if under 10 rounds have passed?
6. Enhanced Familiar: should Flick get the familiar path at all, or should this feat stay out of Flick's pool until a familiar exists?
7. Cantrip Expansion picks: keep the fixed `feat-timber` and `feat-caustic-blast` picks, or let the player choose from the primal list?

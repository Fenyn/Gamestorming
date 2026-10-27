# Sorcerer coverage: level 3 class feature and level 4 feats

Audit date 2026-10-26. No code was changed. Hero: Flick, goblin, elemental bloodline (primal, spontaneous, Charisma).

Sources checked: `classes/sorcerer.json` (level 3 grants only Signature Spells; level 4 grants no class feature), every feat under `packs/pf2e/feats/` whose traits include `sorcerer` at level 3 or 4. There are no level-3 sorcerer feats. Level 4 has exactly seven, matching the expected list:

| Feat | Pack path | Source | Remaster |
| --- | --- | --- | --- |
| Arcane Evolution | `feats/class/sorcerer/level-4/arcane-evolution.json` | Player Core 2 | yes |
| Bespell Strikes | `feats/class/shared-class-feats/level-4/bespell-strikes.json` (oracle, sorcerer, wizard) | Player Core | yes |
| Divine Evolution | `feats/class/sorcerer/level-4/divine-evolution.json` | Player Core 2 | yes |
| Elaborate Flourish | `feats/class/sorcerer/level-4/elaborate-flourish.json` | Advanced Player's Guide | **no (legacy)** |
| Occult Evolution | `feats/class/sorcerer/level-4/occult-evolution.json` | Player Core 2 | yes |
| Primal Evolution | `feats/class/sorcerer/level-4/primal-evolution.json` | Player Core 2 | yes |
| Split Shot | `feats/class/sorcerer/level-4/split-shot.json` | Player Core 2 | yes |

`FeatLookup.ClassFeats("sorcerer", 4)` (`scripts/data/FeatLookup.cs:38`) matches any path under `/feats/class/`, so a FighterComplete-style source audit would include Bespell Strikes from the shared folder.

## Current state, short

- No sorcerer level-3 or level-4 item exists in Core or the host. Grep of `F:\dev\Pf2e.Core\Pf2e.Core` and `ungilded/scripts` for `signature`, `bespell`, `split shot`, `elaborate`, `evolution` (excluding Barbarian Elemental Evolution), `summon animal` finds nothing.
- Flick's freeplay class-feat slots exist at 1, 2, 4 (`FreeplayOptions.Slots`, `scripts/freeplay/FreeplayOptions.cs:224`). The only Flick class options today are Widen Spell, Quickened Casting and Steady Spellcasting (`FreeplayOptions.cs:137-150`) plus shared Reach Spell / Cantrip Expansion.
- Bloodline has no model anywhere. Tradition is hard-coded to Primal for "Sorcerer" in `scripts/presets/WayfarerCasting.cs:24`. The level-0 and level-2 audits record the same gap (`sorcerer-coverage-l2-feats.md`).

## Rows

### Signature Spells (class feature, level 3)

- **RAW:** pick one repertoire spell per spell rank you have; it heightens freely to any slot rank and can be cast at lower ranks down to its minimum. Non-signature spells cast only at the rank they were added to the repertoire. Swapping a signature spell keeps the rank; retraining can move the signature mark.
- **Status: Missing, and Core currently over-grants.** `SpellAction.TryConsumeSlot` path (`Pf2e.Core/Actions/SpellAction.cs:277`) calls `Spellcasting.ConsumeLowestSlotAtOrAbove(Spell.SpellLevel)` (`CharacterComponents/Spellcasting.cs:855`) and `GetCastLevel` (`SpellAction.cs:184`) returns the consumed slot rank. So every repertoire spell heightens automatically whenever lower slots are empty. The caster also cannot choose which slot rank to spend. The host stores repertoire entries as rank copies (`PresetSpells.AtRank`, ids `<id>-rank-N`, `scripts/freeplay/FreeplaySpellbook.cs:48,136`), so "learned rank" is available as `Spell.SpellLevel` on the copy, but nothing marks the minimum rank or a signature flag.
- **Engine hooks needed (Core):** per-character signature set on `Spellcasting` keyed by base spell identity (not the rank copy) with grant-owner tracking like `SetCantripCapacityBonus`; a spontaneous cast request that carries a chosen slot rank; validation: non-signature spell may only use a slot equal to its learned rank (see open question 1), signature spell may use any slot at or above its minimum rank; `GetCastLevel` uses the chosen rank. Keep `ConsumeLowestSlotAtOrAbove` as the legacy default for non-sorcerer spontaneous sources so Delve and other casters keep their behaviour (additive flag on `SpellcastingSource`, for example `UsesSignatureSpells`).
- **Host:** spellbook marks one signature per rank (persist in `FreeplayBuild`); action bar offers a rank choice for signature spells; `NativeSpell` (`scripts/rules/NativeSpell.cs:34`) already reads `context.CastLevel` for Sorcerous Potency, so the bonus follows the chosen rank.
- **Dependencies:** level-0 repertoire model (tradition from bloodline, gift spell per rank). Must exist before Arcane Evolution.
- **Complexity:** M (Core) + M (host rank picker and spellbook mark). AI cast planning (`AI/Planning`) also assumes lowest-slot heightening; check `AISpellPlanningTests` [unverified extent].
- **Tests:** (1) L3 sorcerer, Breathe Fire learned at rank 1, not signature, rank-1 slots empty, rank-2 slots full: cast rejected (or cast at rank 1, per open question 1). (2) Same spell marked signature: cast consumes a rank-2 slot and deals rank-2 damage. (3) Signature spell learned at rank 2 cast in a rank-1 slot at rank 1. (4) Chosen rank above lowest available slot consumes the chosen slot, not the lowest. (5) Wizard/cleric/Delve prepared paths unchanged. (6) Sorcerous Potency adds the chosen rank. (7) Revoking the class feature clears signature marks.

### Arcane Evolution (level 4, arcane bloodlines)

- **RAW:** trained in one skill of choice. During daily preparations pick one repertoire spell as an extra signature spell for the day. Learn a Spell can add arcane spells to a book-like list; preparing one of those adds it to the repertoire temporarily at a chosen rank instead of making it signature.
- **Status:** Missing. Flick cannot take it (elemental is primal).
- **Hooks:** skill choice via existing `SkillTrainingFeature` (`RuleEvents/Features/SkillTrainingFeature.cs`, source-owned grants per R04); daily-preparation hook that adds a signature mark owned by the feat and cleared at next preparation; temporary repertoire entry owned by the feat. Learn a Spell is an exploration/downtime activity with gold cost and no host surface [no host Learn a Spell found].
- **Dependencies:** Signature Spells; bloodline tradition model; a daily-preparation event in Core (host has `Session.Rest`, `FreeplayDirector.Run.cs:57`, but Core has no sorcerer daily-prep callback [unverified: only alchemist `AlchemistDailyPreparation` found]).
- **Complexity:** M without Learn a Spell; L with it.
- **Tests:** prerequisite rejects a primal bloodline; skill becomes trained and reverts on revoke; daily pick makes a non-signature spell heighten that day and stops after the next rest; temporary repertoire spell disappears after the next rest.

### Bespell Strikes (level 4, shared with oracle and wizard)

- **RAW:** free action, once per turn. Requirement: your most recent action was to cast a non-cantrip spell. Until end of turn one wielded weapon or unarmed attack deals +1d6 force and gains the bloodline tradition trait (sorcerer). If the spell dealt a different damage type, use that type instead (player picks if several).
- **Status:** Missing for every class. Fenwick (wizard) could share the Core feature.
- **Hooks available:** `ActionHistory.Action` (`CharacterComponents/ActionHistory.cs`, committed in `BaseAction.cs:304`) gives the most recent committed action, so the requirement can check `SpellAction` with `!Spell.IsCantrip` (focus spells count). `SpellDefinition.DamageType` (`Spellcasting/SpellDefinition.cs:33`) and `DamageRollContext.BonusDamage` (`RuleEvents/Contexts/DamageRollContext.cs:49`, typed `BonusDamage` struct) cover the typed 1d6.
- **Hooks needed:** the free action must not replace `ActionHistory` for its own requirement check order (free action is the next action after the cast, so evaluate before commit); a turn-scoped effect on a chosen weapon or unarmed attack, removed at end of turn and on weapon loss; per-turn use limit; multi-type spell choice through the existing `FighterFeatChoiceEvents.RequestEffect` seam; tradition trait on the strike (primal for Flick; tradition from bloodline, open question 3).
- **Dependencies:** none for Flick beyond knowing her tradition. Whether a spell "dealt" damage needs the cast result as well as `DamageType` [unverified: a missed spell attack may still count as "dealt a different type" by RAW reading; pf2e Foundry leaves it to the player].
- **Complexity:** M.
- **Tests:** rejected after a cantrip, after a Stride, and on the second use in a turn; after Breathe Fire the dagger hit adds 1d6 fire, not force; after Heal (no damage) adds 1d6 force; effect ends at end of turn; critical doubles the dice; the 1d6 is applied once per Strike and mitigated with the weapon damage as a separate type; MAP unaffected; Flick and Fenwick options both route to the same Core feature.

### Divine Evolution (level 4, divine bloodlines)

- **RAW:** one extra slot of your highest rank, usable only for Heal or Harm, castable even if not in the repertoire.
- **Status:** Missing. Flick cannot take it.
- **Hooks:** `DivineFontPool` (`CharacterComponents/DivineFontPool.cs`) is the closest precedent: highest-rank pool, identity match, consumed before normal slots in `SpellAction.cs:160-166` and `:255`, and `GetCastableLeveledSpells` adds the font spell to the bar (`Spellcasting.cs:371`). It holds one identity and a fixed count by level, and a character can hold only one pool. Needs a generalized restricted bonus-slot list (identities set, count 1, rank = highest, refilled with slots).
- **Dependencies:** bloodline tradition; restricted-slot infrastructure.
- **Complexity:** S once the restricted-slot pool exists.
- **Tests:** slot appears at highest rank and moves up on level-up; Heal and Harm both castable from it without being in the repertoire; other spells cannot use it; refill on rest; revoke removes the slot and the bar entries.

### Elaborate Flourish (level 4, legacy APG)

- **RAW:** 1 action, spellshape. If the next action is Cast a Spell, creatures that could cast it do not automatically identify it, and witnesses take -2 circumstance to Recall Knowledge to identify it and to counteract it during casting.
- **Status:** Missing. Core has no spell identification or counterspell for creatures [grep for counteract/identify found only skill DC helpers], so the feat would have no mechanical effect in combat.
- **Hooks:** a spellshape pending flag like `CombatState.PendingWidenSpell` (`CharacterComponents/CombatState.cs:59-130`); a counteract/identify modifier query that nothing calls yet.
- **Complexity:** S for the flag, but it is a no-op until enemy counterspells exist. Recommend skip or mark unsupported (open question 2).
- **Tests (if built):** flag arms and clears on next action; a stub identify check gets -2.

### Occult Evolution (level 4, occult bloodlines)

- **RAW:** trained in one skill. Once per day, spend 1 minute to add one mental occult spell you do not know to the repertoire until the next daily preparations.
- **Status:** Missing. Flick cannot take it.
- **Hooks:** `SkillTrainingFeature`; a temporary repertoire grant owned by the feat with a daily use counter; an out-of-combat activity surface in the host (1 minute is outside an encounter); spell filter by `occult` tradition and `mental` trait.
- **Dependencies:** bloodline tradition; daily-preparation reset; a tradition-wide spell catalog. The host catalog only holds preset spells (`FreeplaySpellbook.Catalog`), so the choice list will be short.
- **Complexity:** M.
- **Tests:** only mental occult spells offered; added spell castable from normal slots; second use the same day rejected; spell removed after rest; skill training reverts on revoke.

### Primal Evolution (level 4, primal bloodlines; Flick qualifies)

- **RAW:** one extra slot of your highest rank, usable only for Summon Animal or Summon Plant or Fungus, castable even if not in the repertoire.
- **Status:** Missing. Neither summon spell exists in Core or the host, and Core has no summoning or minion model. `EncounterCompanions.Register` (`Pf2e.Core/Core/EncounterCompanions.cs:35`) can register a creature mid-encounter, and the Eidolon link (`scripts/rules/EidolonLink.cs`) is the nearest host precedent [not reviewed in depth].
- **Hooks needed:** restricted bonus slot (shared with Divine Evolution); Summon Animal and Summon Plant or Fungus spells: creature choice by level cap from spell rank (rank 2 summons level 1, etc.), minion trait (2 actions when commanded, no reactions unless stated), Sustain to keep it, disappear when the spell ends, summoned trait; creature stat blocks for animals and plants at each cap; host placement, token spawn and command UI.
- **Dependencies:** Signature Spells is not required. Summoning framework is the bulk of the work and is also needed for the rank-by-rank spell audit.
- **Complexity:** S for the slot, L for the summon spells.
- **Tests:** slot at highest rank (rank 2 at level 4); only the two summon spells may use it; summon at rank 2 offers only level-1 or lower creatures; minion acts only when Sustained/Commanded; summoned creature removed when Sustain lapses or the encounter ends; slot refills on rest; slot rank rises at level 5.

### Split Shot (level 4, spellshape)

- **RAW:** 1 action, concentrate, spellshape. If the next action is to cast a spell with no duration that needs an attack roll against a single target, choose a second target in range. One attack roll compared against both ACs. Counts as one attack for MAP. The second target takes half damage and no effects beyond initial damage.
- **Status:** Missing.
- **Flick's qualifying spells:** Ignition (attack cantrip), Elemental Toss (focus spell). Electric Arc, Breathe Fire and Fireball use saves and do not qualify [Ignition and Elemental Toss defense type not verified in the preset data].
- **Hooks available:** spellshape pending pattern (`ReachSpellAction` + `CombatState.ArmReachSpell`, consumed on action-sequence change); `SpellDefinition.Duration`, `DefenseType == SpellAttack`; spell-attack MAP read in `SpellAction.cs` (`GetCurrentMAP`, around line 441); Swipe's one-roll-two-ACs model and second-target choice seam (`Actions/SwipeAction.cs`) for strikes.
- **Hooks needed:** a per-execution second target on the spell request (R02 isolation: store it on the execution, not the shared definition); spell attack resolved once and compared to each AC; second target gets halved initial damage and skips riders (persistent damage, conditions, Ignition's crit persistent fire, Blood Magic target damage [verify ordering with the level-0 Blood Magic row]); MAP increments once; Sorcerous Potency once per creature already holds.
- **Dependencies:** none from earlier levels. Benefits from a generic spellshape state if one is built for Split Shot and Elaborate Flourish together.
- **Complexity:** M.
- **Tests:** arms only with an eligible next spell (rejects area, save, sustained and duration spells); one roll vs two ACs with mixed outcomes; critical on one, hit on the other; second target takes half and no persistent damage; MAP is -5 after, not -10; target out of range rejected before payment; cancelled cast keeps the pending flag per Reach Spell rules; a Stride in between consumes it.

## Shared infrastructure

| Need | Exists? | Notes |
| --- | --- | --- |
| Bloodline identity and tradition on a character | No | Level-0 audit owns it. Evolution prerequisites and Bespell's trait need it. |
| Signature spell set and chosen-rank spontaneous casting | No | Core auto-heightens to the lowest free slot. Additive source flag keeps other casters unchanged. |
| Restricted bonus slot pool (spell identity set, highest rank) | Partial | `DivineFontPool` covers one identity; generalize to a list. Used by Divine and Primal Evolution. |
| Daily-preparation event in Core | No [unverified] | Needed for Arcane and Occult Evolution resets. Host has `Session.Rest`. |
| Temporary repertoire entries owned by a feature | Partial | `CantripExpansionFeature` tracks the entries it granted; reuse that pattern. |
| Skill training choice | Yes | `SkillTrainingFeature`, source-owned grants (R04). |
| Generic spellshape pending state | Partial | Separate flags per feat in `CombatState`. Split Shot can add one more or start a shared record. |
| Spell attack against two targets | No | Swipe has the strike version only. |
| Typed bonus damage on a Strike | Yes | `DamageRollContext.BonusDamage`. |
| Most recent action | Yes | `CombatState.History`. |
| Summoning and minions | No | L-sized; also needed by the spell audit. |
| Counteract / identify spells by creatures | No | Only Elaborate Flourish needs it. |

## Parallel batches

Each batch owns its files. Core and host files are listed separately so a Core agent and a host agent can pair.

- **Batch A, Signature Spells (first).** Core: `CharacterComponents/Spellcasting.cs` (signature set, chosen-rank consume), `Actions/SpellAction.cs` (slot validation and cast rank), `Spellcasting/SpellcastingSource.cs` (flag), new `RuleEvents/Features/Sorcerer/SignatureSpellsFeature.cs`, new tests file. Host: `scripts/freeplay/FreeplaySpellbook.cs`, `FreeplayDirector.Spellbook.cs`, spell rank picker in the action bar. Depends on the level-0 repertoire work landing first or being coordinated, because it touches the same two Core files.
- **Batch B, Bespell Strikes.** Core: new `RuleEvents/Features/BespellStrikesFeature.cs`, new `Actions/BespellStrikesAction.cs`, tests. Host: a new `FreeplayOptions.Sorcerer.cs` (create it here; later batches append), `SkillActionCatalog` granted-action entry, `ActionDetails` rows. Independent of A.
- **Batch C, Split Shot.** Core: new `Actions/SplitShotAction.cs`, `CharacterComponents/CombatState.cs` (pending flag), the spell-attack path in `Actions/SpellAction.cs` and the spell execution type. Conflicts with A on `SpellAction.cs`: run after A or split ownership by method with an agreed seam. Host: second-target picker for spells, presenter for two damage results.
- **Batch D, restricted slots and Divine/Primal Evolution slots.** Core: `CharacterComponents/DivineFontPool.cs` or a new `RestrictedSlotPool.cs`, the slot branch in `SpellAction.cs`, `GetCastableLeveledSpells`. Also conflicts with A on `SpellAction.cs` and `Spellcasting.cs`; run after A. Primal Evolution ships as unsupported until the summon spells exist.
- **Batch E, summoning framework (separate project).** Coordinate with the spell-by-rank audit; it is not a feat task.
- **Batch F, Arcane and Occult Evolution.** After A and a Core daily-preparation event. Not usable by Flick.
- **Spike (last):** `scripts/dev/SkillOutcomeSpike.SorcererLevelFour.cs` modelled on `SkillOutcomeSpike.FighterComplete.cs`: source audit of `FeatLookup.ClassFeats("sorcerer", 4)`, Core ownership of granted actions, unlock gating, and one execution check per supported feat.

Host option ids: Bespell Strikes is shared with Fenwick, so use per-hero ids as `widen-spell-<hero>` does (`bespell-strikes-flick`, `bespell-strikes-fenwick`) and add matching branches in `FreeplayOptionRequirements.cs`.

## Open questions that change the work

1. Can a non-signature repertoire spell use a higher slot unheightened, or must it use a slot of its learned rank? The repertoire text says "a spell slot of an appropriate spell rank" [not resolved from the pack text]. This decides whether Batch A rejects or downgrades such casts.
2. Elaborate Flourish is legacy (APG) and has no effect without enemy counterspells. Skip it, or add it as a recorded no-op?
3. Should bloodline be selectable for freeplay heroes, or is Flick fixed to elemental? If fixed, Arcane, Divine and Occult Evolution only matter for a future sorcerer hero and can be deferred, and Primal Evolution is her only evolution feat.
4. Primal Evolution needs summoning. Offer it as unavailable until summons exist, or hide it?
5. Does Flick's level-4 kit need the level-3 rank choice in the action bar now (UI work), or can Batch A first ship Core rules with the host always choosing the lowest legal slot?

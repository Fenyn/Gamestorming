# Wizard coverage: preparation and spellbook

Audit and build date 2026-10-27. Scope: the Wizard as a prepared caster, levels 1 to 6, in Pf2e.Core and in freeplay (Fenwick). Core paths are under `F:\dev\Pf2e.Core\Pf2e.Core\`; host paths are under `G:\Godot\Gamestorming\ungilded\scripts\`. Core tests are in `Pf2e.Core.Tests\Wizard\WizardPreparationTests.cs`; spike checks are in `dev/FreeplaySpike.WizardPreparation.cs` (`UNGILDED_WIZARD_PREP_ONLY=1` runs only them).

## Audit before this pass

- Core prepared casting existed: `Spellcasting.PrepareSpells`, per-rank slot limits, the school slot curriculum limit, Spell Blending trades, `SwapPreparedSpell`, consumed-spell tracking and `DrainBondedItemAction` (once per combat, granted by nothing).
- A prepared slot could hold a heightened copy only if the copy itself was in the spellbook. The host learned every copy into the book.
- Spent preparations survived a rebuild, but the list of spells cast today did not, so Drain Bonded Item had nothing to recall after a save or a new fight.
- Freeplay had no spellbook. Fenwick's slots took any arcane spell in the freeplay catalog, set once in the camp loadout. There was no preparation between fights.
- The run hero card counted prepared slots with `GetCurrentSlots`, which prepared casts never lower.

## Items

| Item | Status | Files | Test |
| --- | --- | --- | --- |
| Spellbook allowance: 10 cantrips, 5 rank-1 spells, 2 per level of any open rank, curriculum 2 at rank 1 and 1 per new rank | Done | Core `Spellcasting/Prepared/WizardSpellbookRules.cs` | `SpellbookAllowance_*`, `Tally_*` |
| Unified magical theory: no curriculum, one extra 1st-rank pick | Done (extra pick is the chassis agent's reading, see guesses) | `WizardSpellbookRules.Tally(extraFirstRank)`, host `FreeplayPreparation.ExtraFirstRank` | `Tally_ExtraFirstRankPickAndSchoolWithoutCurriculum` |
| Learn a Spell: trained check with the tradition skill, rank DC, cost by rank, half cost on a critical success or critical failure, 1 hour per rank | Done | Core `Spellcasting/Prepared/LearnSpellRules.cs` | `LearnSpell_UsesRankCostAndDc_AndModifiersAdjustTheDegree` |
| Spellbook Prodigy hook | Done | `ILearnSpellModifier` (degree and time); the FEATS agent's `SpellbookProdigyFeature` implements it | same test with a probe |
| Heightened preparation from a lower-rank spellbook spell | Done | `PreparedSpellbook.HeightensSpellbookSpell`, used by `Spellcasting.PrepareSpells` | `PrepareSpells_AcceptsHeightenedCopiesOfSpellbookSpellsOnly`, `HeightenedPreparation_CastsAtItsSlotRank` |
| Spells cast today survive save and load | Done | `SpellLevelSnapshot.CastSpellIds`, `PartyMemberSnapshot`, `Spellcasting.RestoreSlotState`, `Spellcasting.PreparedSpellResolver` | `SlotSnapshot_RestoresHeightenedPreparationsAndTodaysCasts`, spike |
| Drain Bonded Item: once per day, the drained cast refunds only itself | Done | `Actions/DrainBondedItemAction.cs`, `Spellcasting.CleanupBondedItemSpells(cast)`, `SpellAction.TryConsumeSpellSlot` | `DrainBondedItem_OncePerDay_RefundsOnlyTheDrainedCast` |
| Drain listeners | Done | `IBondedItemDrainListener` (used by `UnifiedDrainBondedItemAction`) | `DrainBondedItem_NotifiesListeners` |
| Spell Substitution rules: 10 minutes, unspent slot, same rank, spellbook spell, school slot kept for curriculum | Done | `PreparedSpellbook.cs` (`SpellSubstitutionRules`) | `SpellSubstitution_*` |
| Spell Blending cantrip trade counts toward cantrip preparations | Done | `PreparedSpellbook.CantripCapacity` | `SpellBlending_CantripTradeAddsTwoCantripPreparations` |
| Freeplay spellbook save fields | Done | `freeplay/FreeplayWizardBook.cs`, `FreeplayBuild.WizardBook` | spike |
| Default book (preset cantrips and spells, curriculum, then highest ranks) | Done | `freeplay/FreeplayPreparation.Default` | spike |
| Book stored at run start, so level-ups give free picks | Done | `FreeplaySession.EnsureWizardBooks` (called from `Rebuild`) | spike |
| Slots filled only from the book, heightened to the slot | Done | `FreeplayPreparation.Apply` (end of `RefreshFreeplayCasting`), `FreeplaySpellbook.Eligible` filter | spike |
| Curriculum cantrip: one prepared cantrip must be a curriculum cantrip | Done; the slot is labelled "School slot" and only curriculum cantrips may replace the last one (wizint) | `FreeplayPreparation.PrepareCantrips`, `FreeplaySpellbook.Eligible`, `FreeplaySpellbook.CurriculumCantripsRequired` | spike `One prepared cantrip is a curriculum cantrip`, `The last curriculum cantrip ...` |
| Cantrip count: 5 + curriculum cantrip (+2 with Cantrip Expansion) | Verified (wizint): the 8 cantrips in the old capture were 5 + 1 + 2 from a drafted Cantrip Expansion, not a double count or a Spell Blending trade | `PreparedSpellbook.CantripCapacity` | spike `Wizard prepares 5 cantrips plus ...` |
| Every school's curriculum spells reachable in freeplay | Done (wizint): the freeplay catalog adds every Core-implemented curriculum cantrip and spell of every school and branch; they do not fill other casters' default slots | `FreeplaySpellbook.CurriculumCatalog` | spike `Every school's curriculum spells are in the freeplay catalog` |
| Daily preparations window: open after a rest until time passes | Done | `FreeplayRun.PreparedAtMinute`, `FreeplaySession.PreparationOpen`, `MarkDailyPreparations` (end of `Rest`) | spike |
| Prepare screen (slots by rank, spent state, spellbook choices) | Done | `freeplay/FreeplayDirector.Preparation.cs`, hero card button in `FreeplayDirector.Run.cs` | spike capture `freeplay_preparation.png` |
| Spellbook screen (book by rank, free picks, Learn a Spell at a merchant) | Done | `freeplay/FreeplayDirector.WizardSpellbook.cs`, `FreeplaySession.Preparation.cs` | spike, capture `freeplay_wizard_spellbook.png` |
| Spell Blending in the prep screen | Done | `FreeplaySession.SetSpellBlends`, `FreeplayWizardBook.Blends` | spike |
| Spell Substitution in the prep screen (after the window closes) | Done | `FreeplaySession.SubstituteSpell` | spike |
| Staff Nexus charge choice | Done (chassis API) | `FreeplaySession.SetStaffCharge` → `FreeplayWizardChoice.StaffChargeRank` | spike `Staff Nexus: ...` (wizint) |
| Experimental Spellshaping daily feat | Done (chassis API) | `FreeplaySession.SetDailySpellshape` → `FreeplayWizardChoice.DailySpellshapeFeat` | spike `Experimental Spellshaping: ...` (wizint) |
| Split Slot in the prep screen | Done (FEATS API) | `FreeplaySession.SetSplitSlot`, `FreeplayWizardBook.Split`, `SplitSlotFeature.TryPrepare` in `Apply` | spike `Split Slot: ...` (wizint) |
| Bonded item chosen at daily preparations | Done (wizint) | `FreeplaySession.SetBondedItem`, `FreeplayWizardChassis.Bond` (called from `FreeplayPreparation.Apply`) | spike `The bonded item is chosen during daily preparations` |
| Camp (pre-run) spellbook editing | Done (wizint): "Edit spellbook" on the camp Spells screen; free picks can be taken back and spent again; a run copies the saved book | `FreeplaySession.CampWizardBook/CampAddToSpellbook/CampRemoveFromSpellbook`, `FreeplayDirector.ShowCampWizardBook` | spike `Camp spellbook: ...`, `A run starts with the camp spellbook` |
| Drain Bonded Item requirement "You haven't acted yet on this turn" | Done (wizint) | Core `CombatState.HasActedThisTurn` / `MarkTurnStarted` (called by `TurnManager.StartTurn`), `DrainBondedItemAction`, `UnifiedDrainBondedItemAction` | `DrainBondedItem_RequiresNotHavingActedThisTurn` |
| Drain chips in the combat menu (Drain Bonded Item, Drain Familiar, unified per-rank) | Done | `combat/actions/SkillActionCatalog.Prepared.cs`, `ActionMenuGroups.cs` | spike (catalog id) |
| Spent preparations shown greyed in the spell menu | Done | `combat/actions/SpellEntryFactory.AppendSpentPreparations` | spike |
| Run hero card counts unspent preparations | Done | `FreeplayDirector.Run.ShowParty` | none |
| AI picks only unspent preparations | Existing | `SpellAction.CanPerform` → `HasPreparedSpell`; `AIPCPlanningTests.B_*` | existing |
| AI use of Drain Bonded Item | Done (wizint): before planning, drain when a spell cast today outranks every unspent preparation and 2+ actions remain | Core `AI/AIDrainBondedItem.cs`, called first in `AITurnExecutor.ExecuteTurnCore` | `AiDrainsOnlyWhenTheRecalledSpellOutranksEveryUnspentPreparation` |

## Verification (2026-10-27)

- Core: 13 `WizardPreparationTests` pass. Full suite 5284 passed, 1 failed (`EveryCatalogSpellMatchesThePack`, thrown in the Cleric session's `DroskarDomainSpells.TouchOfObedience`).
- Delve builds. Ungilded builds with no warnings in host scripts.
- `freeplay` with `UNGILDED_WIZARD_PREP_ONLY=1`: 21 checks, 0 failures. `skill_outcome`, `turn_rows`, `combat_events` pass. `spell_outcome` and `spell_coverage` fail on Cleric domain spells (Dazzling Flash, Word of Truth).

## Rulings and RAW readings

- Learn a Spell costs and DCs follow the Player Core table (rank 1: 2 gp, DC 15; rank 2: 6 gp, DC 18; rank 3: 16 gp, DC 20). Freeplay gold stands in for gp.
- A failed Learn a Spell can be retried after the party gains a level (stored per spell in `FreeplayWizardBook.Failed`).
- Curriculum cantrips need no spellbook pick; they come with the school.
- The daily preparations window closes the moment run time advances (travel, exploration casts, treatment, substitution). Changing a slot inside the window re-prepares the hero at once.
- Drain Bonded Item now counts a daily use, not a 999-round cooldown. A cast of a spell that the drain did not restore spends its slot and leaves the drain active for the turn.

## Guesses

- Unified magical theory adds one extra 1st-rank spellbook pick. This follows the chassis ledger; the school text is not in the bundled pack.
- Learn a Spell is a trained action (legacy skill table placement).
- Default books prefer Fenwick's preset spells; the rest are filled by name order.

## Left

- Nothing from the first pass. The three items listed here were closed by the integration agent (wizint, 2026-10-27).
- Drain Bonded Item rule text: the bundled pack has no actions compendium. The requirement "You haven't acted yet on this turn" is from Player Core as remembered, not checked against the pack.

`Rest` now ends with `MarkDailyPreparations`, which also runs `FreeplayWizardChassis.Prepare` (Staff Nexus charges) for each hero.

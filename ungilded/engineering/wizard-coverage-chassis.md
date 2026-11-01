# Wizard chassis coverage, levels 1-6 (Remaster)

Owner tag `wizchassis`. The Core rules are in `F:\dev\Pf2e.Core\Pf2e.Core\Classes\Wizard\` and the Core tests are in `Pf2e.Core.Tests\Wizard\WizardChassisTests.cs`.

## Class features

| Item | Status | File | Test |
|---|---|---|---|
| Arcane school picker (catalog of 13 schools) | Done | `WizardSchoolCatalog.cs` | `CatalogListsTheRemasterSchoolsAndLeavesOutRunelordSchools`, `EverySchoolHasSchoolSpellsAndACurriculumUnlessUnified` |
| Curriculum slot per castable rank | Done (existing Spellcasting seam) | `ArcaneSchoolFeature.cs` | `CurriculumSchoolAddsASlotPerRankACantripAndAFocusPointThenRevokes`, `SchoolSlotTakesOnlyCurriculumSpells` |
| Extra curriculum cantrip | Done as +1 cantrip capacity | `ArcaneSchoolFeature.cs` | same |
| School spell + 1 Focus Point | Done; spell resolved by id | `ArcaneSchoolFeature.cs` | same |
| Rooted Wisdom branches (5) | Done | `WizardSchoolCatalog.cs` | `RootedWisdomMergesItsBranchCurriculum` |
| Unified Magical Theory: no curriculum, bonus L1 wizard feat | Done | `ArcaneSchoolFeature.cs` | `UnifiedMagicalTheoryHasNoCurriculumAndGrantsTheBonusFeat` |
| Unified Magical Theory: Drain Bonded Item once per rank | Done | `ArcaneBondFeature.cs` (`UnifiedDrainBondedItemAction`) | `UnifiedMagicalTheoryDrainsOncePerRank` |
| Unified Magical Theory: extra 1st-rank spellbook spell | PREP agent (spellbook tally) | `Spellcasting/Prepared/WizardSpellbookRules.cs` | n/a |
| Arcane bond, Drain Bonded Item | Feature done; action owned by the agent editing `Actions/DrainBondedItemAction.cs` | `ArcaneBondFeature.cs` | `ArcaneBondGrantsDrainBondedItem` |
| Thesis: Spell Blending | Done (existing Spellcasting trades; thesis feature sets the source) | `ArcaneThesisFeature.cs` | `ThesisFeatureSetsTheSourceThesisAndRevokes`, `SpellBlendingFollowsTheTradeLimits` |
| Thesis: Spell Substitution | Thesis flag done; rules by PREP agent | `Spellcasting/Prepared/PreparedSpellbook.cs` (`SpellSubstitutionRules`) | PREP tests |
| Thesis: Experimental Spellshaping | Done (first feat, daily feat from L4) | `ArcaneThesisFeature.cs` | `ExperimentalSpellshapingGrantsAFirstLevelSpellshapeFeat`, `ExperimentalSpellshapingAddsADailyFeatFromFourthLevel` |
| Thesis: Improved Familiar Attunement | Done (Familiar feat, extra abilities by level, Drain Familiar) | `ArcaneThesisFeature.cs`, `ArcaneBondFeature.cs` | `ImprovedFamiliarAttunementGrantsAFamiliarExtraAbilitiesAndDrainFamiliar` |
| Thesis: Staff Nexus | Done; staff spells in the combat Spells menu (wizint) | `StaffNexusFeature.cs`, `Actions/ISpellCastResource.cs`, hook in `SpellAction.cs`; host `combat/actions/StaffSpells.cs`, `SpellEntryFactory.AppendStaffSpells` | `StaffNexusCastsFromAHeldStaffWithCharges`; spike `Staff Nexus: ...` |
| Proficiencies (Reflex expert 5, through L19) | Done | `WizardChassis.cs` `Progressions()` | `ReflexBecomesExpertAtFifthLevel` |
| Light armor untrained (was trained by ClassDefinition default) | Fixed | `ungilded/scripts/presets/PresetClasses.cs` | spikes |

## Host

| Item | Status | File |
|---|---|---|
| School picker (with branch and UMT feat) | Done | `scripts/freeplay/FreeplayDirector.WizardChassis.cs` |
| Thesis picker (spellshape feats, staff spells, charge rank) | Done | same |
| Fenwick class from the chassis in freeplay | Done; story mode keeps the Battle Magic overlay | `scripts/freeplay/FreeplayWizardChassis.cs`, `PresetClasses.BuildWizard(chassis)` |
| Save fields | `FreeplayBuild.Wizard` (`FreeplayWizardChoice`) | `scripts/freeplay/FreeplayRoster.cs` |
| Drafts skip feats the chassis grants | Done | `FreeplayOptions.Eligible` calls `FreeplayWizardChassis.Granted` |
| Drain actions in the combat menu | Done (PREP agent) | `combat/actions/SkillActionCatalog.Prepared.cs` |
| Wizard class feat slots start at level 2 (`classes/wizard.json` classFeatLevels) | Done (wizint); old saves drop level 1 wizard picks | `FreeplayOptions.Slots`, `FreeplayPickRepair.cs` |
| Bonded item chosen at daily preparations | Done (wizint) | `FreeplayWizardChoice.BondedItem`, `FreeplayWizardChassis.Bond`, `FreeplaySession.SetBondedItem`, Prepare screen |
| Experimental Spellshaping daily feat at each daily preparation; daily list leaves out feats already owned | Done (wizint) | `FreeplayWizardChassis.DailySpellshapeOptions(level, build)` |

## Core API for the PREP agent

- `ArcaneSchoolFeature.Get(actor)`: `.School` (`WizardSchoolDefinition`), `.CurriculumCantripSlots` (1, or 0 for UMT), `.IsUnifiedMagicalTheory`.
- `WizardSchoolDefinition.IsCurriculumSpell(spell)` and `IsCurriculumCantrip(spell)` match pack ids and host `-rank-N` copies. `CurriculumIdsAtRank(rank)`, `CurriculumCantripIds`, `HasCurriculum`.
- The curriculum cantrip is one extra cantrip of capacity (`Spellcasting.CantripCapacity` includes it). The preparation screen must require one prepared cantrip to be a curriculum cantrip.
- `StaffNexusFeature.Get(actor).Staff(actor)`: `.Spells` (castable copies with `ExternalResource`), `.Charges`. `Expend(actor, preparedSpell)` at daily preparations.
- `Spellcasting.RestoreBondedItemSpells(Func<SpellAction,bool> filter)` restores a subset (unified magical theory).

## School spell ids the SPELLS agent owns

Initial: protective-wards, force-bolt, earthworks, friendly-push, unexpected-windfall, augmented-body, charming-push, scramble-body, halcyon-mists, fortify-summoning, grasping-vine, hand-of-the-apprentice, debilitating-terror.
Advanced (Advanced School Spell, level 8): rune-of-observation, energy-absorption, community-restoration, rapid-retreat, capital-dividend, conjured-clockwork, invisibility-cloak, shifting-form, call-the-ten, spiral-of-horrors, unsettling-knowledge, interdisciplinary-incantation, shroud-of-the-mantis.
All 13 initial spells are in Core now (`WizFocus1`). `PresetSpells.ForceBoltId` is the Core id `force-bolt`, and the old id `preset-force-bolt` is a host alias. A school without its spell still gets its Focus Point.

## Hooks from other agents

- The arcane bond sets `WizardBondedItem` to the main-hand item when none is set, and clears it under Improved Familiar Attunement.
- Enhanced Familiar with Improved Familiar Attunement gives four abilities plus the thesis bonus (`FamiliarBond.Capacity`). This is tested.
- `DailyPreparationRules.Prepare` walks a copy of the feature list, because Experimental Spellshaping grants and revokes its daily feat there.

## Rulings and guesses

- Not selectable: School of Thassilonian Rune Magic (needs the runelord class archetype) and the Rage of Elements elemental school (needs the elementalist archetype).
- Red Mantis Magic School is selectable. Its access condition in the adventure is not modelled.
- Drain Familiar needs a living familiar. The exact Remaster requirement text was not in the pack; this is a guess.
- Unified magical theory drain: each rank is its own action and its own daily use, spent when the action is used.
- Experimental Spellshaping daily feat: the pack text says "during your daily preparations", so it is picked on the Prepare screen after each rest (and as a default in the camp thesis picker). The thesis's first feat and drafted feats are not offered as the daily feat; before this fix the default daily feat was the first feat and so granted nothing.
- Staff Nexus: the staff is any held weapon whose item id contains "staff". The expended spell is the last prepared spell of the chosen rank. Merging into another staff and rebuilding a destroyed staff are not modelled. The general staff rule (prepared casters spend a slot to cast with fewer charges) is not modelled.
- Spell Blending trades never touch the curriculum slot (existing behaviour).

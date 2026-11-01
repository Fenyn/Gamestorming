# Wizard class feats, levels 1-6 (Remaster)

Core catalog: `F:\dev\Pf2e.Core\Pf2e.Core\RuleEvents\Features\Wizard\WizardFeatCatalog*.cs` (partial `RegisterLevelN`).
Host offers: `scripts/freeplay/FreeplayOptions.Wizard.cs`. Host actions: `scripts/combat/actions/SkillActionCatalog.Wizard.cs`.
Core tests: `Pf2e.Core.Tests/Wizard/WizardFeatCatalogTests.cs`, `WizardLevel1And2Tests.cs`, `WizardLevel4And6Tests.cs`.

| Lvl | Feat | Status | Core file | Test |
|---|---|---|---|---|
| 1 | Counterspell (Prepared) | built | `Wizard/Level1/CounterspellPreparedFeature.cs` | `Counterspell*` (3) |
| 1 | Familiar | audited, offered | `Familiar/FamiliarFeature.cs` | catalog |
| 1 | Reach Spell | audited, offered | `Wizard/ReachSpellFeature.cs` | catalog (cost, traits) |
| 1 | Spellbook Prodigy | built | `Wizard/Level1/SpellbookProdigyFeature.cs` (ILearnSpellModifier) | `SpellbookProdigy*` (2) |
| 1 | Widen Spell | audited, offered | `Sorcerer/WidenSpellFeature.cs` | catalog |
| 2 | Cantrip Expansion | audited, offered | `CantripExpansionFeature.cs` | catalog |
| 2 | Conceal Spell | built | `Wizard/Level2/ConcealSpellFeature.cs` + subtle support | `ConcealSpell*`, `WithoutConceal*` |
| 2 | Energy Ablation | fixed, offered | `EnergyAblationFeature.cs`, `Actions/EnergyAblationAction.cs` | `EnergyAblation*` (2) + Sorcerer chassis test |
| 2 | Enhanced Familiar | audited, offered | `Familiar/FamiliarFeature.cs` | catalog |
| 2 | Nonlethal Spell | built | `Wizard/Level2/NonlethalSpellFeature.cs` | `Nonlethal*` (2) |
| 4 | Bespell Strikes | audited, offered (arcane) | `Sorcerer/Level4/BespellStrikesFeature.cs` | catalog |
| 4 | Call Wizardly Tools | built | `Wizard/Level4/CallWizardlyToolsFeature.cs` | `CallWizardlyTools*` |
| 4 | Linked Focus | built | `Wizard/Level4/LinkedFocusFeature.cs` | `LinkedFocus*` (2) |
| 4 | Spell Protection Array | built | `Wizard/Level4/SpellProtectionArrayFeature.cs` | `SpellProtectionArray*` (2), `IrresistibleMagicCuts*` |
| 6 | Convincing Illusion | built | `Wizard/Level6/ConvincingIllusionFeature.cs`, `Spellcasting/Illusions/DisbeliefReactions.cs` | `ConvincingIllusion*` (2) |
| 6 | Explosive Arrival | built | `Wizard/Level6/ExplosiveArrivalFeature.cs` | `ExplosiveArrival*` (2) |
| 6 | Irresistible Magic | fixed, offered | `IrresistibleMagicFeature.cs` | `IrresistibleMagicCuts*` |
| 6 | Split Slot | built | `Wizard/Level6/SplitSlotFeature.cs` | `SplitSlot*` (2) |
| 6 | Steady Spellcasting | audited, offered | `Druid/SteadySpellcastingFeature.cs` | catalog |
| - | Spell Penetration, Advanced School Spell | legacy, no longer offered; old saves drop these picks and reopen the slot (wizint) | `WizardFeatCatalog.Legacy`, host `FreeplayPickRepair.cs` | catalog; spike `An old save drops legacy ...` |

Host reaction cards (wizint): `counterspell-prepared` and `convincing-illusion` rows in `scripts/data/ActionDetails.Options.cs`. Freeplay wizard class feat slots now start at level 2 (`classes/wizard.json`).

## Fixes to existing feats
- Energy Ablation: the action had no traits, cost or feature grant; resistance used the spell's type and was removed at the start of the turn after next. Now: 1 action, spellshape; resistance to an energy type of the caster's choice (default the spell's type); ends at the end of the wizard's next turn; spirit is not an energy type for this feat.
- Irresistible Magic: applied only to innate status bonuses and to any save the wizard caused. Now: only the wizard's spells, and also the Spell Protection Array bonus.

## Shared Core additions (small, additive)
- `SpellshapeEffect.OnBound`, `SpellCastAction.IsSubtle`: subtle casts record no witness, skip manipulate reactions, and `SpellCastTrigger.CanBeSeenBy` is false.
- `SpellContext.DrainedBondedItem`, set in `SpellAction.TryConsumeSpellSlot`.
- `ReactionManager.OfferFeatureReaction` (`Core/ReactionManager.FeatureReactions.cs`), `ReactionTrigger.Feature`.
- `IllusionDisbelief` and Phantasmal Treasure's Will save call `DisbeliefReactions`.

## Rulings and guesses
- Counterspell: cantrip preparations cannot be expended; the highest-rank prepared copy is expended; only foes are countered; AI uses it at 50% or better.
- Spell Protection Array covers the 4 squares around a grid intersection (RAW 5-ft burst); the intersection is the south-east corner of the chosen square (wizint fix; test asserts the 4 squares). Every other burst in Core is still square-centred (`AreaCalculator.GetBurstTiles`), so a RAW burst of radius r covers (2r+1) squares across instead of 2r. That general change touches every burst spell, aim previews and the AI and was not made. The array's squares are not filtered by line of effect. Sustain is not allowed on the turn it is made; 10 wizard turns maximum. Creatures registered after the circle is made or sustained are not covered.
- Explosive Arrival: no save, as printed; the summoned creature is not damaged.
- Convincing Illusion: on the synchronous touch path (walking into an illusory object) the reaction is used automatically when available.
- Call Wizardly Tools: bonded item is `WizardBondedItem.Get`; until the chassis sets it, the main-hand weapon at grant time.
- Split Slot: expending a copy of a split spell from another slot counts as using the split slot.

## For the chassis and preparation agents
- Arcane bond: call `WizardBondedItem.Set(wizard, item)` when the bonded item is chosen.
- Preparation UI: call `SplitSlotFeature.TryPrepare(caster, first, second)` after normal preparation; `PrepareError` gives the reason text. Daily reset comes through `IDailyPreparationFeature`.
- Linked Focus works from the cast (`SpellContext.DrainedBondedItem` plus curriculum check), not `IBondedItemDrainListener`. The unused `linkedFocusFeature` field in `DrainBondedItemAction` can go.
- Improved Familiar Attunement: Enhanced Familiar's base of four abilities belongs to the thesis.

# Core feature configuration audit

Audit date: 2026-10-24. This is the field inventory for R04 in [the engineering tracker](../ENGINEERING_TRACKER.md). The baseline build reported 26 CS0649 warnings and one CS0169 warning. The first two implementation waves repaired 12 configuration fields. The other 14 CS0649 fields remain open; their warnings were not suppressed. One CS0169 warning also remains.

## Implemented

| Field | Change | Verification |
| --- | --- | --- |
| `HealingHandsFeature.healSpellIdentity` | Added a constructor and validated identity property. Grant rejects missing identity and replaces any previous subscription for the character. Ungilded uses the Core feature with its existing Bonus handler priority. | Healing matches shared identity at ranks 1, 3, and 5, preserves dice count and flat healing, rejects unrelated spell identities despite matching names, ignores other casters, and stops after revoke. |
| `ElementalResistanceFeature.resistanceType` | Added a constructor and validated damage-type property. Added explicit DefenseProfile registration mode. The default mitigation-handler mode remains available for legacy consumers. Ungilded's existing HalfLevelResistanceFeature delegates to Core. | DefenseProfile mode displays the value, uses highest resistance rather than adding two sources, preserves unrelated sources on revoke, and refreshes the amount on re-grant after level changes. Legacy mode still reads the current level at damage time. |
| `TwinParryFeature.twinParryEffect` | Added a constructor and validated effect property. Revoke uses the effect that was granted even if configuration changes later. | Configured effects can activate; parry bonuses are 1 or 2 as appropriate; revoke removes both activation state and the AC modifier. Missing dependencies fail before registration. |

`PresetSpells.AtRank` copies `Identity = s.Identity`, so ranked Heal preparations retain `PresetSpells.HealIdentity`. The old `preset-heal` string-prefix test has been removed from RosterFeatRules. The HalfLevelResistanceFeature wrapper remains to preserve its existing host API and source references.

The ten tests in `Pf2e.Core.Tests/Rules/FeatureConfigurationTests.cs` passed. These tests use local fixtures and need no external content pack.

## Second implementation wave

| Field or fields | Change | Verification |
| --- | --- | --- |
| `AssuranceFeature.assuredSkill` | Validated selected skill, configured at construction or through its property. | Assurance uses the selected skill's proficiency and rejects invalid enum values. |
| `SkillTrainingFeature.trainingSkill`, `DualSkillTrainingFeature.firstSkill`, `secondSkill` | Validated choices and source-owned minimum ranks in SkillProficiencies. | Re-grant and revoke preserve other grants, permanent training and later rank upgrades. |
| `AutomaticKnowledgeFeature.targetSkill`, `AutomaticKnowledgeAction.targetSkill` | The feature grants a configured action. Execution checks ownership, expert proficiency, matching Assurance and an active encounter. Usage is shared across action instances for the same actor, skill and round. | Focused checks cover grant/revoke, prerequisites, round/encounter reset, separate actors, free-action commitment, disruption and Concentrate restrictions. |
| `RecallKnowledgeAction.knowledgeIsPowerFeature` | Optional dependency property exposes the study branch. | Matching feature owners receive the configured study effect; missing configuration preserves the optional behavior. |
| `AIProfile.overrideIntelligence`, `intelligenceOverride` | One nullable, validated intelligence override replaces the unassignable private pair. | Configured override and fallback behavior are covered. |

The 18 tests in SkillFeatureConfigurationTests pass without external data packs. Both knowledge actions now declare Concentrate. Automatic Knowledge uses shared commitment and consumes its round attempt on disruption.

Automatic Knowledge currently supports creature identification during an active encounter and retains the existing +2 DC adjustment. Alternate identification skills and arbitrary knowledge topics remain unsupported by the current identification model. This work does not claim complete feat coverage.

## Remaining field inventory

Paths below are relative to `F:/dev/Pf2e.Core/Pf2e.Core`.

| Field or fields | Current effect | Next implementation boundary |
| --- | --- | --- |
| `Actions/DrainBondedItemAction.linkedFocusFeature` | The Linked Focus restoration branch cannot be configured. | Add a dependency API and test that only an actor with the configured feature regains focus. |
| `Conditions/AfflictionStageDamageEffect.stageDamage` | No stage damage table can be supplied. | Add validated stage data; test stage transitions, damage attribution, and an absent stage. |
| `Conditions/DiseaseStageEffect.stageEffects` | No stage condition table can be supplied. | Add validated stage data and test source ownership when adding/removing stage conditions. |
| `Conditions/DiseaseStageEffect.lethalStage` | Zero disables the lethal-stage branch. | Expose the optional lethal-stage policy with stage-table validation and a death regression. |
| `Core/BattleRunner._running` | IsRunning always returns false. | Decide whether IsRunning means encounter activity or active event presentation; implement that contract under R03/R05. This field is not feature configuration. |
| `RuleEvents/Features/CleverImproviserFeature.untrainedImprovisationFeat` | The feature cannot grant its linked Untrained Improvisation dependency and logs a missing-configuration warning. | Add validated dependency configuration and test grant/revoke ownership. |
| `RuleEvents/Features/DomainInitiateFeature.domain` | Grant/revoke return without changing focus spells or pool size. | Add validated domain configuration and test duplicate grant, pool cap, and revocation. |
| `RuleEvents/Features/NaturalAmbitionFeature.bonusClassFeat` | The bonus feat cannot be configured and the grant path logs a warning. | Add a validated chosen-feat dependency and test grant/revoke ownership. |
| `RuleEvents/Features/PreciseDebilitationsFeature.debilitatingStrikeFeature` | The source-matching branch returns without applying bonus precision damage. | Configure the paired feature and test matching and unrelated debilitation sources. |
| `RuleEvents/Features/RendFeature.eligibleStrikeIndices` | Null deliberately admits all strikes, but callers cannot restrict eligibility. | Expose an optional copied index set and test mixed strike pairs. Retain null/all behavior for existing callers. |
| `RuleEvents/Features/SpecialtyCraftingFeature.specialty` | The specialty cannot be chosen. The current implementation applies its bonus to all crafting checks. | Configure the specialty; keep its current broad crafting behavior explicit until checks carry specialty context. |
| `RuleEvents/Features/StrikeRiders/ConditionStrikeRider.recurringSaveOverride` | The recurring save override cannot be supplied; its enabling flag also has no public configuration path. | Extend the existing Create factory with an optional override and test recurring saves. |
| `RuleEvents/Features/StrikeRiders/ConditionStrikeRider.targetTraitImmunity` | A creature-trait immunity filter cannot be supplied. | Add optional factory data and test matching creature traits and unrelated targets. |
| `RuleEvents/Features/StrikeRiders/ConditionStrikeRider.isIncapacitation` | Incapacitation adjustment cannot be enabled for a rider. | Add optional factory data and test targets on both sides of the level threshold. |

## Compatibility limits

Core retains parameterless construction for the three changed features. Healing Hands and Twin Parry now reject missing required dependencies at grant time. Their earlier unconfigured behavior silently did nothing. Elemental resistance retains the legacy default damage type and mitigation mode for existing callers.

DefenseProfile resistance is fixed at grant and must be re-granted after a level change, matching Ungilded's previous behavior. The legacy mode continues to evaluate level on each damage event. These modes are explicit because changing the legacy mode would also change resistance stacking and inspection behavior.

TwinParryEffect still binds to the TurnManager singleton available when it registers. Moving a granted effect between encounter managers remains an R03 lifecycle task. No change here makes that service instance-owned.

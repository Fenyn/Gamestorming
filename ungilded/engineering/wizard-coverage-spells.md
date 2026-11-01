# Wizard coverage: spells (levels 1-6, Remaster)

Owner: wizard spells agent (`wizspells`), 2026-10-27. Core paths are under `F:\dev\Pf2e.Core\Pf2e.Core\Spellcasting\Catalog\Spells\`.

## Audit

- Every common Remaster arcane spell of ranks 0-3 in the pack is in Core (257 of 257). The 365-spell Sorcerer pass covered them.
- Missing were 41 uncommon or rare arcane spells of ranks 0-3. A wizard reaches an uncommon spell only through a school curriculum, so only the curriculum ones below were built. The rest stay out of scope.
- Spell DC and spell attack come from the casting source's `SpellcastingAbility` (`StatsCalculator.SpellSources.cs`). A wizard source with Intelligence gives Intelligence. Test: `SpellDCAndAttackComeFromIntelligence`.
- Tradition gating reads `SpellDefinition.Traditions` (`SpellDatabase.IsOnList`, `CantripExpansionFeature`). No change was needed.
- No wizard class feat of levels 1-6 grants a focus spell. Advanced school spells come from the level 8 feat Advanced School Spell, so none is reachable by level 6.

## School spells (batch WizFocus1, all rank 1 focus)

`WizFocus1Spells.InitialSchoolSpell` maps school id to spell id. The chassis agent wires the grants.

| Spell | School | Status | Test |
| --- | --- | --- | --- |
| force-bolt | school-of-battle-magic | built: auto-hit 1d4+1 force, +1d4+1 per 2 ranks | ForceBoltHitsWithoutARoll..., ForceBoltHeightens... |
| protective-wards | school-of-ars-grammatica | built: aura +1 status AC, Sustain grows 5 ft to 30 ft | ProtectiveWardsGivesACBonus... |
| earthworks | school-of-civic-wizardry | built: difficult terrain burst 5/10/15 ft by actions, 1 minute. Interact to clear and the 4th-rank flying rule are not built | EarthworksBurstGrowsWithActions |
| charming-push | school-of-mentalism | built: -1 circumstance vs caster / no hostile actions vs caster / plus stunned 1 | AFailureStopsHostileActions..., ACriticalFailureAlsoStuns |
| scramble-body | school-of-protean-form | built: sickened 1 / sickened 2 + slowed 1 tied to sickened | ScrambleBody... |
| fortify-summoning | school-of-the-boundary | built: +1 status to all checks and DCs on a creature the caster summoned, 1 minute | FortifySummoningRejects...; spike casts it on a summoned animal |
| hand-of-the-apprentice | school-of-unified-magical-theory | built: spell attack, held trained melee weapon dice + spellcasting modifier. Critical specialization not built | HandOfTheApprentice... |
| friendly-push | school-of-gates | built: willing creature moves up to 10 ft in a straight line, Sustain moves again. No vertical push | FriendlyPushMoves..., FriendlyPushRejectsAFoe |
| unexpected-windfall | school-of-kalistrade | built: encumbered 1 round / while sustained / plus prone | UnexpectedWindfall... |
| augmented-body | school-of-magical-technologies | built: four variants (physical resistance, clockwork fist, climb 20, +10 Speed). Double Leap is a marker | AugmentedBodyGivesThePickedAugment |
| halcyon-mists | school-of-rooted-wisdom | built: rank d8 temp HP, ends one persistent acid/bleed/fire/poison/void (largest), concealed to target's next turn | HalcyonMists... |
| grasping-vine | school-of-the-reclamation | built: grabbed with spell DC as Escape DC; Escape ends it; critical failure moves the target 10 ft. Item targets, vine HP and Sustain Reposition not built | GraspingVine... |
| debilitating-terror | red-mantis-magic-school | built: same degrees as Charming Push, fear trait | AFailureStopsHostileActions... |

Deferred: School of Thassilonian Rune Magic and its seven sins (rare, needs the Runelord class archetype). Their initial spells cutting-eye, all-encompassing-hunger, precious-gleam, hearts-hook, crescent-scepter, reclined-apport and vengeful-glare are not built. Their rank 0-3 curricula are in Core except thief-of-fortune (Envy).

## Curriculum spells (batch Wiz1)

Every rank 0-3 curriculum spell of every other Remaster school is in Core. These were missing and are now built:

| Spell | Rank | School | Status | Test |
| --- | --- | --- | --- | --- |
| veil-of-privacy | 3 | Ars Grammatica, Kalistrade, Thassilonian | built: exploration ward record, 8 hours | VeilOfPrivacyWards... |
| mind-reading | 3 | Mentalism | built: exploration utility, Intelligence comparison and surface thoughts by degree. The 1-hour immunity is not tracked | spike |
| warping-pull | 2 | Gates | built: damage reaction, ally teleports toward caster, resistance 5 (+5 per 2 ranks) to that damage | spike (reaction path) |
| echo-jump | 3 | Gates | built: 10-ft emanation force damage, then teleport up to 30 ft | spike |
| mental-map | 2 | Reclamation | built: exploration, +2 circumstance Survival and Recall Knowledge for 24 hours | MentalMapOnAnAlly... |
| locate | 3 | Reclamation | built: exploration navigation record, 10 minutes | spike |
| overwhelming-memory | 3 | Reclamation | built: four memory variants, stupefied 2/3 while sustained | OverwhelmingMemory... |
| kgalaserkes-axes | 2 | Uzunjati | built: +1 status attack; 2-action retaliation +2 circumstance damage | KgalaserkesAxesOneAction... |
| ibexs-harvest | 3 | Uzunjati | built: 1/2/3-action forms, temp HP and one mental-damage target | IbexsHarvest... |
| trade-items | 3 | Gates | not built: Core has no item swap between creatures | - |
| thief-of-fortune | 3 | Envy (deferred school) | not built: needs effect copying through a counteract check | - |

## Results (2026-10-27)

- Core: 5243 passed, 2 failed, 6 skipped. The 2 failures are `DroskarDomainSpellTests.TouchOfObedience...` from the Cleric session. Wizard spell tests: 61 (`Rules/Spells/WizFocus1/`), all pass. Parity has 11 new override lines (WIZFOCUS-1, WIZ-1).
- spell_coverage spike: 22 of 22 wizard spells cast. The wizard school check passes for 18 schools. The spike fails overall only on `dazzling-flash` (Cleric domain spell).

## Freeplay reach (wizint)

The freeplay spell catalog held only preset, utility and exploration spells, so curriculum spells such as Battle Magic's rank 2 Mist and Resist Energy were missing (spellbook showed "Curriculum 2 / 3"). `FreeplaySpellbook.CurriculumCatalog` now adds every Core-implemented curriculum cantrip and spell of every school and branch. They are kept out of other casters' default slot fill. Spike check: `Every school's curriculum spells are in the freeplay catalog` (ranks 0-3).

## Spike

`SpellCoverageSpike.Wizard.cs`: Fenwick casts the WizFocus1 spells; `fortify-summoning` setup summons an animal first; `CheckWizardSchools` checks every Remaster school's initial spell and rank 0-3 curriculum in the catalog (Thassilonian deferred). Lane `WIZFOCUS-1` in `SpellCoverageSpike.Lanes.cs`. The Wiz1 spells are cast by the catalog loop (lane UNASSIGNED). Rules text comes from SpellGen.

# Spell coverage plan (Sorcerer, Remaster, ranks 0-3)

Plan date 2026-10-26. Planning only. It merges `sorcerer-coverage.md`, `spell-coverage-rank1.md`, `spell-coverage-rank2.md` and `spell-coverage-rank3.md` into one set of lanes and batches.

User decisions applied:

- Remaster only. Legacy (`remaster: false`) spells, cantrips and bloodlines have no batches. They are listed in "Deferred".
- Host spells with wrong numbers are fixed for every hero who uses them (batch H1).
- No runtime pack import (O04). Spells are C# in Core and checked against the pack by a test.
- Elaborate Flourish is out.

Scope, counted from the pack (common, has a tradition, not focus or ritual, `remaster: true`):

| Group | Count |
| --- | --- |
| Cantrips | 49 |
| Rank 1 | 107 (Heal and Harm already in Core) |
| Rank 2 | 111 |
| Rank 3 | 76 |
| Bloodline focus spells, initial | 11 |
| Bloodline focus spells, advanced (L6 Advanced Bloodline) | 11 |
| Blood magic effects | 11 |
| Total spells | 365 |

A script check confirms that every Remaster id above is in exactly one batch.

Paths: Core is `F:\dev\Pf2e.Core\Pf2e.Core\`, Core tests are `F:\dev\Pf2e.Core\Pf2e.Core.Tests\`, host is `G:\Godot\Gamestorming\ungilded\scripts\`.

## 1. Unified lanes

| Lane | Meaning | Rank-1 audit | Rank-2 audit | Rank-3 audit | Sorcerer audit |
| --- | --- | --- | --- | --- | --- |
| DAMAGE | Spell attack or basic save, one type, area, multi-target, interval heightening, healing | ATK, BSAVE, AREA, MULTI, HEAL | DMG | DMG | cantrip "spell attack", "basic save" |
| DAMAGE-PLUS | Second damage type, splash, trait-conditional damage, nonlethal, temp HP from damage dealt | MULTIDMG, TRAIT, NONLETHAL | DMG+ | DMG+ | multi-component spell damage |
| CONDITION | One condition by degree of a save | SAVE | COND | COND | S size |
| CONDITION-PLUS | Several conditions per degree, condition tied to persistent damage, re-save, escalation, persistent dice heightening, afflictions | COND, PERSIST, AFFLICT | COND+, PERS, AFFL | COND+, blister-bomb | - |
| HEIGHTEN-FIXED | Per-rank override table (targets, duration, bonus, area growth) | FIXHT, AREAHT | `fixed` column | HFIX | heightening row |
| VARIANT | Action-count variants with overrides; two-round casts | VAR | VAR, "2rd" | VAR2R | - |
| EFFECT | Spell-owned effect on a creature: status bonus, resistance, weakness, temp HP, senses, speeds, fortune, Dismiss, until-daily-prep | EFFECT, THP, WEAK, FORTUNE | FX | BUFF | timed status effects, buff cantrips |
| AURA | Emanation that moves with the caster, Sustain growth | AURA | (ZONE rows) | ZONE (aura rows) | Angelic Halo |
| SUSTAIN | SustainEffect subclasses, granted repeat actions, scheduled ticks | SUSTAIN, REPEAT | SUS | SUSTAIN, ACT, DELAY | - |
| MOVE | Forced movement from a spell, pull to a point, caster movement, teleport | FORCED, MOVE | MOVE | FORCE, SELFMOVE | gale-blast |
| ZONE | Spell-made grid areas with duration, lighting | TERRAIN | ZONE | ZONE | light |
| WALL | Walls and created objects with cover, HP, projectile filters | OBJECT | (steel-fortifications) | WALL | - |
| COUNTERACT | Counteract checks against effects and conditions | COUNTER | CTR | COUNTER | - |
| REACTION | Spell cast as a reaction; contingency grants | REACT | RXN, CONT | REACT, CONTING | eat-fire |
| COMPEL | Forced action choice, action lock, action-trait flat checks | CONTROL | (charitable-urge, paranoia) | behold-the-weave, croak-voice | - |
| SUMMON | Summon trait minions; control of an existing creature | SUMMON | SUMMON | CONTROL | - |
| FORM | Battle form and size change | FORM | FORM | FORM | - |
| STRIKE | Weapon or unarmed modifiers, item targets, spell shields | STRIKEMOD | OBJ (combat rows) | ITEM | shield, glass-shield |
| ILLUSION | Invisibility, disbelief, illusory objects and creatures | - | STEALTH | shared-invisibility | figment |
| EXPLORE | Out-of-combat record with a duration and payload; information and remote senses | UTIL | EXPL, INFO, OBJ (non-combat rows) | EXPLORE, SENSE | exploration cantrips |
| COMPANION | Needs a familiar, companion or minion | (pet-cache) | COMP | envenom-companion, familiars-face | - |

Small lanes build their own engine inside their spell batch. DAMAGE-PLUS uses the chassis damage components. HEIGHTEN-FIXED and VARIANT are schema work in I0.

## 2. Infrastructure batches (Core unless marked host)

In-flight agents (do not duplicate):

| Agent | Owns | Delivers |
| --- | --- | --- |
| Chassis | `Actions/SpellCastAction*.cs`, `Actions/WidenSpellAction.cs`, `SpellFormulaContext`, `Spellcasting/BloodlineDefinition.cs`, `Spellcasting/Catalog/SpellCatalog*.cs`, `RuleEvents/Features/Sorcerer/*`, damage files | Damage components, 1-round timed effect helper, pending-spellshape seam, spell rank on damage results, spell result record, blood magic interface, catalog registry |
| Signature | `Actions/SpellAction.cs`, `CharacterComponents/Spellcasting.cs`, `Spellcasting/SpellcastingSource.cs` | Cast at chosen rank, RAW spontaneous heightening, signature spells |
| Familiar | `Pf2e.Core/Companions` (or `Minions`), `RuleEvents/Features/Familiar/` | Minion rules, Command a Minion, familiar |

| Batch | Builds | Owns | Waits on |
| --- | --- | --- | --- |
| I0 Schema and component seam | Additive fields on `SpellDefinition`: condition list per degree (old single slot stays the first entry), fixed-heighten table, area growth on heightening, per-variant overrides (condition, push distance, per-shard damage), two-round variant flag, persistent dice heightening, counteract rider data (target trait, e.g. light), `AiHint` (damage, debuff, buff, heal, zone, summon, utility), `Remaster` flag, description text. A per-target component seam (`ISpellTargetComponent`, run after the degree is known) so lane batches add behaviour without editing `SpellCastAction`. Registers catalog spells into `Data/SpellDatabase.cs` behind a flag (see question 2). | `Spellcasting/SpellDefinition.cs`, `Spellcasting/SpellCostVariant.cs`, `Spellcasting/SustainEffect.cs`, new `Spellcasting/Components/*`, new `Spellcasting/Heightening/*`, `Data/SpellDatabase.cs`; one call site each in `Actions/SpellCastAction.Execution.cs` and `Actions/SpellAction.cs` (handed over after Chassis and Signature land); tests `Rules/Spells/Schema*` | Chassis; Signature for the `SpellAction.cs` call site |
| I1 Parity test and generator | `SpellCatalogParityTests`: every catalog id is compared with the pack through `Import/SpellImporter.cs` (rank, traditions, traits, cost, range, area, targets, save and basic flag, damage dice and type, interval heightening, duration, sustained). Generator described in section 7. | `Pf2e.Core.Tests/Rules/Spells/SpellCatalogParity*`, new `F:\dev\Pf2e.Core\tools\SpellGen\*` (not in any solution Delve builds) | Chassis registry API; I0 field names (I0 publishes them first) |
| I2 Effect engine | Spell effect definitions and tracker, durations (rounds, minutes, until daily preparations), Dismiss action, temp HP grant, resistance and weakness grant, senses and speeds, fortune and misfortune on attack rolls, refresh on daily prep. Builds on the chassis 1-round helper. | new `Spellcasting/Effects/*`, new `Actions/DismissSpellEffectAction.cs`, tests `Rules/Spells/Effects*` | I0, Chassis |
| I3 Zone engine | Core zone registry that fills the `TileEffectRules` delegates: difficult terrain, concealment, light and darkness, save on enter or turn start, damage, Sustain to move, Dismiss. Host bridge and footprint mesh. | new `Spellcasting/Zones/*`, `Utilities/TileEffectRules.cs` (additive), host new `combat/SpellZoneBridge.cs`, host new `combat/SpellZoneMesh*.cs`, one registration line in host `rules/EngineEncounterScope.cs` (coordinate with the R03 lifecycle agent) | I0; R11 accepted |
| I4 AI planner, pass 1 | See section 2a. Damage, debuff and condition scoring from `AiHint` and condition lists, fixed-heighten rank choice, variant choice, held-slot rule revisited for debuffs. Host Sorcerer AI calls the Core focus spell instead of the host `elemental-toss` sequence. Enemy innate spells gated (question 2). | `AI/Planning/SpellPlanNode.cs`, new `AI/Planning/SpellPlanNode.Hints.cs`, `AI/Planning/PlanAssembler.cs`, `AI/Targeting/AIAreaTargeting.cs`, host `combat/ClassAi.cs`, host `combat/AllyAiRules.cs`; tests `Rules/AI/SpellPlan*` | I0; DMG-2 and FOCUS-1 for test spells (can start before they finish) |
| I5 AI planner, pass 2 | Buff target choice (who gains most), zone placement for own-side and enemy zones, summon and Command a Minion use, reaction-spell prompts for AI casters, Sustain choice. | new `AI/Planning/SpellPlanNode.Effects.cs`, `.Zones.cs`, `.Summons.cs`, `.Reactions.cs`, `AI/Planning/PlanAssembler.cs` (handed over from I4) | I2, I3, SUMMON-1, REACT-1, I4 |

### 2a. AI spell selection today

| Place | What it does | Gap for new spells |
| --- | --- | --- |
| `AI/Planning/SpellPlanNode.cs` | Plans every `SpellAction` in `AvailableActions`. Heals pick the most wounded ally. Cost variants plan one plan each. Slotted single-target offence is held when the caster has an offensive cantrip. Untargeted spells plan as self-casts with a null target. | Buffs, debuffs, zones, summons and reactions have no target logic. Ally-mode aimed areas are skipped. |
| `AI/Planning/SpellPlanNode.VitalityVoid.cs` | Heal and Harm channel. | None. |
| `AI/Planning/PlanAssembler.cs` `ScoreSpellNode` | Score = 6 + 1.5 x rank, + heal value, + 4 per enemy in area, - 3 per ally in area. | No value for conditions, effects or zones. |
| `AI/Targeting/AITargetSelector.cs`, `AIAreaTargeting.cs` | Primary target and enemy-maximising area placement. | No ally placement. |
| `AI/BehaviorTree/StrategyTrees.cs` | Adds `SpellPlanNode` to the trees. | None. |
| `Core/CreatureActionBuilder.cs` `AppendResolvedSpells` | Bestiary creature spells resolve by slug through `SpellDatabase.GetById`. | Registering catalog ids makes bestiary casters cast them at once. |
| host `combat/ClassAi.cs` | Wayfarer classes run a fixed host action list; Sorcerer runs `elemental-toss`. Then `FeatAi.Act`. | Must switch to the Core focus spell when FOCUS-1 lands. |
| COMPEL-1 owns new `AI/Planning/CompelledPlanNode.cs` | (new) Forced action choice, like `ConfusedPlanNode.cs`. | - |

## 3. Spell batches

File rule: each batch owns `Spellcasting/Catalog/Spells/<Batch>/*` (catalog entries), its lane engine folder, and tests `Pf2e.Core.Tests/Rules/Spells/<Batch>/*`. Batch folder names drop the hyphen (`Dmg1`, `Expl3`). No batch edits `Spellcasting/Catalog/SpellCatalog*.cs` (Chassis) or another batch's folder. Every batch fixes its own ids to pack numbers, including ids that host presets use today.

Size: S fits I0 fields; M needs a rider or the batch's lane engine; L needs a new subsystem.

### DAMAGE

| Batch | Size | Owns (beyond the rule above) | Waits on | Spell ids |
| --- | --- | --- | --- | --- |
| DMG-1 cantrip damage | 18, S/M | - | Chassis | caustic-blast daze divine-lance electric-arc frostbite haunting-hymn ignition needle-darts telekinetic-projectile timber void-warp vitality-lash live-wire phase-bolt slashing-gust gouging-claw puff-of-poison spout |
| DMG-2 rank 1-3 damage and single condition | 25, S | - | I0 | R1: acidic-burst breathe-fire concordant-choir force-barrage sacred-beasts thunderstrike enfeeble fear shockwave signal-skyrocket. R2: blazing-bolt splinter-volley noise-blast sudden-blight vomit-swarm blistering-invective deafness fear-the-sun ghoulish-cravings stupefy. R3: crashing-wave fireball lightning-bolt blindness slow |
| DMG-3 damage riders | 10, M/L | `Spellcasting/DamageRiders/*` | I0 | R2: exploding-earth. R3: chilling-darkness crisis-of-faith holy-light magnetic-acceleration moonlight-ray noxious-metals vampiric-feast curse-of-lost-time elemental-annihilation-wave |

### CONDITION-PLUS

| Batch | Size | Owns | Waits on | Spell ids |
| --- | --- | --- | --- | --- |
| COND-1 conditions and afflictions | 20, M | `Spellcasting/Afflictions/*` | I0 | R1: befuddle briny-bolt dehydrate dizzying-colors flourishing-flora grim-tendrils phantom-pain sleep goblin-pox spider-sting. R2: fungal-infestation laughing-fit sticky-fire advanced-scurvy feast-of-ashes. R3: coral-scourge paralyze cup-of-dust earthbind blister-bomb |

### EFFECT and AURA

| Batch | Size | Owns | Waits on | Spell ids |
| --- | --- | --- | --- | --- |
| EFF-1 buffs | 32, S/M | - | I2 | C: guidance forbidding-ward rousing-splash stabilize take-root warp-step. R1: anticipate-peril endure fleet-step mystic-armor protection soothe tailwind sure-strike. R2: resist-energy blur false-vitality oaken-resilience darkvision tremorsense gecko-grip loose-times-arrow slough-skin penumbral-disguise cauterize-wounds fungal-hyphae. R3: haste heroism sand-form feet-to-fins bracing-tendrils whirling-scarves |
| EFF-2 debuffs and riders | 14, M | - | I2 | C: tangle-vine. R1: agitate chilling-spray ill-omen penumbral-shroud weaken-earth leaden-steps. R2: albatross-curse magnetic-repulsion silence frog-tongue acid-grip water-walk share-life |
| AURA-1 auras | 9, M | `RuleEvents/Features/Spells/Auras/*` | I2 | R1: bless bane benediction malediction. R2: reapers-lantern. R3: focusing-hum tempest-cloak anointed-ground. Focus: angelic-halo |

### SUSTAIN and MOVE

| Batch | Size | Owns | Waits on | Spell ids |
| --- | --- | --- | --- | --- |
| SUS-1 sustain and granted actions | 11, M/L | `Spellcasting/Sustain/*`, new `Actions/GrantedSpellAction.cs`, `Spellcasting/Scheduling/*` | I0 | R1: camel-spit spirit-link liberating-command. R2: animated-assault floating-flame spiritual-armament calm. R3: enthrall lashing-rope hypercognition elemental-absorption |
| MOVE-1 forced and caster movement | 10, M | `Spellcasting/Movement/*` (spell forced-movement component, pull to a point, teleport) | I0 | C: gale-blast. R1: hydraulic-push kinetic-ram pummeling-rubble jump hippocampus-retreat. R2: telekinetic-maneuver. R3: gravity-well dive-and-breach levitate |

### ZONE and WALL

| Batch | Size | Owns | Waits on | Spell ids |
| --- | --- | --- | --- | --- |
| ZONE-1 static zones | 23, M | - | I3 | C: scatter-scree. R1: grease mud-pit noxious-vapors gust-of-wind. R2: mist entangling-flora web burrow-ward elemental-zone pave-ground rubble-step expeditious-excavation gentle-breeze cleanse-air helpful-wood-spirits. R3: cave-fangs hypnotize sea-of-thought pillar-of-water soothing-blossoms safe-passage lotus-walk |
| ZONE-2 light and moving zones | 10, L | `Spellcasting/Zones/Moving/*`, `Spellcasting/Zones/Light/*` | I3; question 6 | C: light. R2: darkness radiant-field revealing-light everlight. R3: antlion-trap aqueous-orb mad-monkeys rouse-skeletons shifting-sand |
| WALL-1 walls and objects | 10, L | `Spellcasting/Walls/*` | I3; R11 cover | R1: protector-tree shattering-gem tether wall-of-shrubs interposing-earth. R2: steel-fortifications. R3: dividing-trench wall-of-shadow wall-of-thorns wall-of-wind |

### COUNTERACT, REACTION, COMPEL

| Batch | Size | Owns | Waits on | Spell ids |
| --- | --- | --- | --- | --- |
| COUNTER-1 counteract | 5 + riders, L | `Spellcasting/Counteract/*` (reads the I0 rider data, so riders on chilling-darkness, holy-light, moonlight-ray, darkness, revealing-light, see-the-unseen, pave-ground work without editing other batches) | I2, I3, DMG-3, ZONE-2 | R2: dispel-magic clear-mind sound-body sure-footing cleanse-affliction |
| REACT-1 reactions and contingency | 14, M | `Spellcasting/Reactions/*`, `Core/ReactionManager.cs` (additive triggers) | I2 | C: eat-fire. R1: air-bubble curse-of-recoil gentle-landing schadenfreude. R2: blood-vendetta brine-dragon-bile helpful-reload hidebound propulsive-breeze animus-mine instant-armor. R3: blastback cloud-dragons-cloak wooden-double |
| COMPEL-1 compulsion | 10, L | `Spellcasting/Compulsion/*`, new `AI/Planning/CompelledPlanNode.cs` | I2 | R1: charm command déjà-vu (slug has accents) forced-mercy sanctuary. R2: charitable-urge paranoia phantasmal-treasure. R3: behold-the-weave croak-voice |

### SUMMON, FORM, STRIKE, ILLUSION

| Batch | Size | Owns | Waits on | Spell ids |
| --- | --- | --- | --- | --- |
| SUMMON-1 summon trait | 7, L | `Spellcasting/Summoning/*` on the Familiar agent's minion model | Familiar, SUS-1; question 7 | R1: summon-animal summon-construct summon-fey summon-lesser-servitor summon-plant-or-fungus summon-undead phantasmal-minion |
| SUMMON-2 other minions | 6, L | `Spellcasting/Summoning/Extra/*` | SUMMON-1 | R2: summon-elemental ghostly-carrier illusory-creature final-sacrifice marvelous-mount. R3: bind-undead |
| FORM-1 battle forms | 7, L | `Spellcasting/Forms/*` | I2 | R1: pest-form. R2: animal-form enlarge shrink humanoid-form one-with-plants. R3: insect-form |
| STRIKE-1 strike modifiers and spell shields | 16, M/L | `Spellcasting/StrikeMods/*`, `Spellcasting/SpellShields/*` | I2 | C: shield glass-shield. R1: conductive-weapon infuse-vitality runic-body runic-weapon wooden-fists shielded-arm. R2: blazing-armory clad-in-metal claws-of-the-otter lock-item magnetic-attraction shatter dancing-shield. R3: ghostly-weapon |
| ILLU-1 illusion and invisibility | 5, L | `Spellcasting/Illusions/*` | I2; R11 hidden and undetected rules | C: figment. R1: illusory-object. R2: invisibility see-the-unseen. R3: shared-invisibility |

### EXPLORE

Each spell is castable and stores an exploration record. Payload consumers in the host are H7.

| Batch | Size | Owns | Waits on | Spell ids |
| --- | --- | --- | --- | --- |
| EXPL-1 record and cantrips | 17, S | new `Spellcasting/Exploration/*` | I0; question 5 | C: bullhorn deep-breath detect-magic detect-metal draw-moisture glamorize illuminate know-the-way message prestidigitation read-aura root-reading sigil summon-instrument telekinetic-hand time-sense tremor-signs |
| EXPL-2 rank 1 | 26, S | - | EXPL-1 | alarm ant-haul buoyant-bubbles carryall cleanse-cuisine create-water disguise-magic fold-metal foraging-friends illusory-disguise imprint-message instant-pottery invisible-item item-facade lock mending message-rune mindlink object-reading pet-cache share-lore temporary-tool thoughtful-gift vanishing-tracks ventriloquism weave-wood |
| EXPL-3 rank 2 | 20, S | - | EXPL-1 | animal-messenger augury create-food dismantle embed-message empty-pack environmental-endurance falsify-heat fireproof knock peaceful-rest shape-wood speak-with-animals spirit-sense status thermal-remedy translate voice-on-the-breeze water-breathing waterproof |
| EXPL-4 rank 3 | 16, S | - | EXPL-1 | animal-vision clairaudience cozy-cabin dream-message familiars-face moths-supper one-with-stone primal-chorus scrying-ripples shadow-spy show-the-way shrink-item speak-with-plants threefold-aspect time-pocket wanderers-guide |

### FOCUS (bloodlines)

| Batch | Size | Owns | Waits on | Ids |
| --- | --- | --- | --- | --- |
| FOCUS-1 initial focus spells and blood magic | 10 spells + 11 effects, M | `Spellcasting/Catalog/Spells/Focus1/*`, `RuleEvents/Features/Sorcerer/BloodMagic/*` (handed over by Chassis when it lands) | I0, Chassis blood magic interface | Spells: tentacular-limbs barbed-spear gluttons-jaws diabolic-edict flurry-of-claws elemental-toss (damage type by influence) faerie-dust jealous-hex ancestral-memories undeaths-blessing. Blood magic: aberrant aesir angelic demonic diabolic draconic elemental fey hag imperial undead. angelic-halo is in AURA-1. |
| FOCUS-2 advanced focus spells | 11, M/L | `Spellcasting/Catalog/Spells/Focus2/*` | I2, I3, MOVE-1; question 9 | aberrant-whispers wings-of-the-valkyrie angelic-wings swamp-of-sloth embrace-the-pit dragon-breath elemental-motion fey-disappearance horrific-visage extend-blood-magic drain-life |

Heal and Harm stay in `DivineSpellCatalog`. The Chassis registry or I0 registers them under their slugs.

Elemental gifts for Flick through rank 3: breathe-fire and thunderstrike (DMG-2), tailwind and resist-energy (EFF-1), pummeling-rubble and hydraulic-push (MOVE-1), cleanse-cuisine (EXPL-2), fireball and lightning-bolt (DMG-2), wall-of-wind (WALL-1).

## 4. Host integration batches

| Batch | Builds | Owns | Waits on |
| --- | --- | --- | --- |
| H1 Preset fixes for every hero | `PresetSpells` and `UtilityCantrips` delegate each ported id to Core. Old `preset-*` and `freeplay-*` ids become aliases of the pack slugs. All wrong numbers change for every hero at once. Spike baselines that change are updated with the reason in the tracker. | `data/PresetSpells*.cs`, `data/UtilityCantrips.cs`, `data/PresetDeities.cs`, `presets/PresetCharacters.cs`, `presets/PresetClasses.cs`, `presets/BulwarkWayfarers.cs`, `presets/FeatCantrips.cs`, `rules/WayfarerFeature.cs` (the `preset-fear` line only), the listed dev spikes | DMG-1, DMG-2, COND-1, EFF-1 |
| H2 Spellbook | Freeplay spellbook lists Core spells by tradition and rank, Remaster only, gift spells locked and allowed off-tradition, signature marks, exploration filter per question 5. | `freeplay/FreeplaySpellbook.cs`, `freeplay/FreeplayMinorMagic.cs`, `presets/WayfarerCasting.cs`, `presets/PresetFreeplay.cs` | Signature, I0; runs beside H1 |
| H3 Sorcerer host rules | Delete host Elemental Toss and host Sorcerous Potency. Point signature abilities and spell reach at Core. The bloodline picker and save fields stay with `sorcerer-coverage.md` batch 5. | `rules/ClassActions.cs`, `rules/ClassMagic.cs`, `rules/NativeSpell.cs`, `rules/SpellReach.cs`, `combat/SignatureAbilities.cs`, `data/ActionDetails.HostRules.cs` | FOCUS-1, Chassis potency, I4 (`ClassAi.cs`) |
| H4 Action details text | Hover and detail rows for condition lists, fixed heightening, effects, zones, damage components and variants. Follows the "screen is not a narrator" rule. | `data/ActionDetails.Spells.cs`, new `data/ActionDetails.SpellEffects.cs`, `combat/SpellSkillViews.cs`, `combat/TargetPreviewFactory.cs` | I0, I2, I3 |
| H5 VFX hooks | Data table that maps a spell to an effect scene. The default comes from damage type and delivery (ray, burst, cone, line, touch, buff, zone), so most spells need no entry. Presenter hook. | new `fx/SpellFxCatalog.cs`, new `fx/SpellFx*.cs`, new `combat/GodotPresenter3D.Spells.cs`, one hook call in `combat/GodotPresenter3D.cs` | I0, I3 |
| H5b Effect scenes | One effect per delivery shape, built with the vfx-studio skill. One render agent at a time. | `tools/vfx/spell_*`, `scenes/fx/spell_*`, `assets/fx/spell_*` | H5 |
| H6 Coverage spike | Walks the Core catalog and checks that every in-scope id resolves, casts in a test encounter and has a detail row. Extends the Sorcerer spike from `sorcerer-coverage.md`. Rerun after every wave. | new `dev/SpellCoverageSpike*.cs`, its runner line in `README.md` | I0 |
| H7 Exploration surface | Out-of-combat cast and record consumers (camp, map, dialogue checks). | new `story/ExplorationSpellFlags.cs`, camp or map cast UI files chosen at the time | EXPL-1; question 5 |

### H1 impact (grep of `presets/`, `dev/`, `data/`, `rules/`)

| Wrong id today | Pack fix | Heroes affected |
| --- | --- | --- |
| preset-electric-arc | 2d4, not 1d4 | Spore, Grub, Sera, Hilde, Flick, Fenwick |
| preset-frostbite | 60 ft; crit fail weakness 1 bludgeoning | Spore, Grub, Sera, Hilde, Flick, Fenwick |
| preset-daze | 60 ft; crit fail stunned 1 | Oskar, Wynn, Vasska, Tharr; FeatCantrips |
| preset-divine-lance | 2d4 at 60 ft, sanctified | Oskar, Tharr |
| preset-ignition | melee d6 option; crit persistent fire | Flick, Fenwick; FeatCantrips |
| preset-telekinetic-projectile | damage type by object | Wynn, Vasska; FeatCantrips; PresetClasses wizard school |
| preset-fear | crit fail fleeing; 3rd rank 5 targets | Sera, Oskar, Wynn, Vasska (x2), Tharr, Fenwick; `rules/WayfarerFeature.cs` |
| preset-breathe-fire | heightened +2d6 | Spore, Grub, Hilde, Flick (x2), Fenwick (x2); PresetClasses; PresetDeities |
| preset-force-barrage | 1-3 actions, one shard per action | Sera (x2), Vasska, Fenwick; PresetClasses |
| preset-soothe | +2 status vs mental for 1 minute | Wynn |
| freeplay-needle-darts, freeplay-enfeeble, freeplay-grim-tendrils, freeplay-thunderstrike, freeplay-slow | numbers in the audits | No fixed hero. Offered in the freeplay spellbook. |

preset-fireball and freeplay-lightning-bolt already match the pack.

Spikes that will change and need new baselines: `SkillOutcomeSpike.MinorMagic.cs` (ignition), `SquadAssemblySpike.ActionCards.cs`, `.Loadouts.cs` (breathe-fire, fireball), `.SpellDescriptions.cs` (thunderstrike), `.SpellRules.cs` (fireball), `SpellOutcomeSpike.Ranks.cs`, `SpellOutcomeSpike.Cleric.cs`, `ActionExecutionSpike.cs`, `CombatEventsSpike.Outcomes.cs`, `SkillOutcomeSpike.cs`, and `freeplay_spike`. The prologue numbers change for Thunderstrike, Breathe Fire, Force Barrage and Fear.

## 5. Waves

| Wave | Starts when | Batches in parallel |
| --- | --- | --- |
| W0 | now | Chassis, Signature, Familiar (in flight) |
| W1 | Chassis lands | I0 (its `SpellAction.cs` call site waits for Signature), I1, DMG-1 |
| W2 | I0 lands | DMG-2, DMG-3, COND-1, I2, I3, MOVE-1, SUS-1, FOCUS-1, I4, EXPL-1 (if question 5 allows), H6 |
| W3a | I2 and I3 land | EFF-1, ZONE-1, WALL-1, STRIKE-1, REACT-1, COMPEL-1, SUMMON-1 (also needs Familiar and SUS-1), H3, H4 |
| W3b | same, as capacity allows | EFF-2, AURA-1, ZONE-2, FORM-1, ILLU-1, EXPL-2, EXPL-3, EXPL-4, H5 |
| W4 | W3 lands | COUNTER-1, SUMMON-2, FOCUS-2, I5, H1, H2, H5b, H7 |
| W5 | W4 lands | Final H6 run and tracker update. No new batches. |

Batch count: 6 infrastructure, 26 spell, 8 host (H1-H7 plus H5b), 40 in total.

## 6. Deferred (legacy, no batches)

| Group | Ids |
| --- | --- |
| Cantrips (11) | acid-splash approximate ghost-sound healing-plaster infectious-enthusiasm musical-accompaniment protect-companion ray-of-frost read-the-air tame wash-your-luck |
| Rank 1 (26) | admonishing-ray animal-allies animate-rope biting-words breadcrumbs buffeting-winds draw-ire echoing-weapon fashionista gravitational-pull helpful-steps horizon-thunder-sphere juvenile-companion lose-the-path magic-stone necromancers-generosity negate-aroma putrefy-food-and-drink quick-sort restyle seashell-of-stolen-sound shillelagh shocking-grasp snowball synchronize thicket-of-knives |
| Rank 2 (32) | acid-arrow ash-cloud befitting-attire brand-the-impenitent death-knell enhance-victuals extract-poison faerie-fire feral-shades flame-wisp guiding-star heat-metal ignite-fireworks inner-radiance-torrent iron-gut lucky-number mimic-undead mirror-image persistent-servant phantom-crowd quench rapid-adaptation restoration sonata-span spiritual-weapon spys-mark summoners-precaution summoners-visage thundering-dominance timely-tutor umbral-extraction warriors-regret |
| Rank 3 (25) | agonizing-despair blazing-dive bottomless-stomach claim-curse days-weight distracting-chatter envenom-companion impending-doom life-connection mind-of-menace oneiric-mire ooze-form organsight phantom-prison positive-attunement roaring-applause sculpt-sound secret-page shadow-projectile shift-blame stinking-cloud time-jump wall-of-water warding-aggression web-of-eyes |
| Bloodlines (7) | genie harrow nymph phoenix psychopomp shadow wyrmblessed, with their focus spells (genies-veil unraveling-blast nymphs-token rejuvenating-flames sepulchral-mask dim-the-light, advanced hearts-desire invoke-the-harrow blinding-beauty shroud-of-flame spirit-veil steal-shadow) and blood magic |
| Host presets not in the Remaster pack | freeplay-shocking-grasp, freeplay-acid-arrow, freeplay-inner-radiance-torrent (legacy); freeplay-searing-light, freeplay-scorching-ray (not in the pack); freeplay-sudden-bolt (uncommon). They stay as host presets, unchanged. See question 11. |

## 7. Generator recommendation: yes

| Point | Detail |
| --- | --- |
| Volume | 343 Remaster spells plus 22 focus spells, about 12 metadata fields each, about 4,300 values to transcribe. |
| Error rate by hand | 18 of the 26 host preset spells disagree with the pack on at least one number (15 Remaster, 3 legacy). |
| Cost | One batch (part of I1). It is a C# console under `F:\dev\Pf2e.Core\tools\SpellGen\` that reuses `Import/SpellImporter.cs`, the same mapping the parity test uses. |
| Output | Per batch, a regenerable `<Batch>.Meta.g.cs` with metadata only (rank, traditions, traits, cost, range, area, targets, save, damage dice and type, interval and fixed heightening, duration, sustained, description). The agent writes behaviour in `<Batch>.Rules.cs`. Overrides are explicit in the rules file. |
| Runtime | Nothing reads the pack at runtime. The tool runs at dev time and its output is checked in. |
| Limit | Degree-of-success effects are prose in the pack. The generator does not write them. |
| Parity test | Still needed. It checks hand overrides and the spells written before the generator exists (DMG-1, Heal, Harm). |

## 8. Open questions

1. Does the Chassis registry let a batch add spells from its own file with no shared list edit? Every batch file pattern above assumes it does.
2. Registering catalog ids in `SpellDatabase` makes bestiary creatures with those spells cast them at once, so prologue encounters change. Should registration be on for all creatures, or limited to a whitelist per encounter?
3. Does save data store spell ids? If it does, H1 must keep the old `preset-*` and `freeplay-*` ids as permanent aliases.
4. Should the pack description text be shown in a details panel, or does each spell need a short authored hover? 365 authored hovers would be a batch of its own.
5. Where can exploration spells be cast: a camp or map screen, story events only, or nowhere yet? This decides whether EXPL-1 to EXPL-4 store records or are display-only, and whether H7 exists.
6. Is combat lighting going to be wired (`LightingRules.TileLightLevelProvider`)? Without it, ZONE-2 light spells and darkvision have no combat effect.
7. Should summons come from the bestiary pack through `CreatureFactory`, or from a short authored list per spell?
8. Should spells that need a companion or minion (familiars-face, final-sacrifice, pet-cache) be offered to a Sorcerer who has none?
9. Is FOCUS-2 (L6 Advanced Bloodline) in scope now, or after the L6 feat pass?
10. Core has no elevation or flight model that I found. levitate, earthbind, wings-of-the-valkyrie and angelic-wings need one. Build it in MOVE-1, or treat flight as a flag?
11. Should the off-pack host presets in section 6 stay for existing loadouts, or be removed?
12. R11 is still in review. I3, WALL-1 and ILLU-1 depend on its cover and hidden rules.

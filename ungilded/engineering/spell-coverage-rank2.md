# Rank-2 spell coverage (Sorcerer, all bloodlines)

Audit only. Date 2026-10-26. Sources: `F:\dev\Pf2e.Core\Data\pf2e-source\packs\pf2e\spells\spells\rank-2` (common, `system.level.value == 2`, not focus, ritual or cantrip) and `class-features/bloodline-*.json` for rank-2 sorcerous gifts.

## 1. Counts

| Tradition | Common rank 2 | Remaster | Legacy (`remaster: false`) | Core | Host preset (partial) | Missing |
| --- | --- | --- | --- | --- | --- | --- |
| Arcane | 100 | 82 | 18 | 0 | 1 (acid-arrow) | 99 |
| Divine | 60 | 47 | 13 | 0 | 1 (inner-radiance-torrent) | 59 |
| Occult | 77 | 58 | 19 | 0 | 1 (inner-radiance-torrent) | 76 |
| Primal | 98 | 81 | 17 | 0 | 1 (acid-arrow) | 97 |
| Distinct | 143 | 111 | 32 | 0 | 2 | 141 |

Complexity across the 143: S 83, M 55, L 5.

Only 10 spells fit the current `SpellDefinition` with no new lane: acid-arrow, blistering-invective, deafness, fear-the-sun, fungal-infestation, ghoulish-cravings, noise-blast, stupefy, sudden-blight, vomit-swarm. Even these have small riders noted in the table.

Every rank-2 sorcerous gift is a common spell, so no uncommon spell is added. Gifts: Stupefy (Aberrant, Hag), Spiritual Armament (Aesir, Angelic), Enlarge (Demonic, Genie ifrit), Floating Flame (Diabolic), Blazing Bolt / Augury / Blood Vendetta / Shatter (Draconic arcane / divine / occult / primal), Resist Energy (Elemental, Wyrmblessed), Laughing Fit (Fey), Create Food / Invisibility / Water Walk / Revealing Light (Genie janni / jaathoom / faydhaan / jabali), Augury (Harrow), Dispel Magic (Imperial), Calm (Nymph, Psychopomp), See the Unseen (Phoenix, Undead), Darkness (Shadow). Genie 2nd reads "variable (see Genie Type)" in the pack, so I took the spells from the type table at the end of the description.

Host presets at rank 2 that are not on this list: `freeplay-sudden-bolt` (pack: uncommon, legacy, out of scope), `freeplay-scorching-ray` (not in the pack; the Remaster name is Blazing Bolt), `freeplay-grim-tendrils` (pack rank 1; host has it at rank 2, already reported in `sorcerer-coverage.md`).

## 2. What the Core pipeline does today

- `Actions/SpellCastAction.cs` is the only concrete spell action. It resolves data on `SpellDefinition`: one `DamageFormula` and one `DamageType`, attack or basic/effect save, one `SpellConditionEffect` (one condition by degree, optional crit-fail extra and success condition, optional persistent dice), healing, the Heal/Harm channel, `CostVariants` for action-count variants, and interval heightening (`HeightenIncrement` plus bonus dice). Fixed heightening (`fixed: 4, 7`) has no field; `HeightenNotes` is a string.
- `SpellDefenseType.None` sets the degree to Failure, so a buff spell applies `ConditionEffect.ValueOnFailure` (`SpellAction.ApplyConditionByDegree`). That works only for conditions in the closed `Conditions/Condition.cs` enum.
- `SustainEffect` is abstract with no subclasses. `SustainedSpellTracker` removes conditions from sustained spells when they lapse.
- The class remarks in `SpellCastAction.cs` say forced movement is omitted. `Utilities/ForcedMovementExecutor.cs` now exists and other actions use it, so the remark is out of date, but the spell path still does not call it (checked by grep).
- Building blocks that exist but no spell uses: `Utilities/CounteractCheck.cs`, `Utilities/SizeChangeRules.cs`, `Utilities/TransformationRules.cs` (grants unarmed attacks only), `Utilities/TemporaryImmunityRules.cs`, `Data/TileEffectData.cs` with `TileEffectRules` (delegates set by a host manager; Ungilded sets only `TileBlockedByZone` in `EngineEncounterScope.cs`), `DefenseProfile.AddResistance`, and the conditions Invisible, Concealed, Hidden, Undetected, Calmed, Quickened, Webbed, Fascinated, Deafened and Dazzled.
- `Import/SpellImporter.cs` builds `ImportedSpell` DTOs only. Nothing converts them to `SpellCastAction`.

## 3. Lanes

`spell-coverage-rank1.md` did not exist when I finished, so these lane names are mine. They line up with the gaps in `sorcerer-coverage.md` section 4 where noted.

Existing (data on `SpellDefinition`):

| Lane | Meaning |
| --- | --- |
| DMG | One damage formula and type, spell attack or basic save, single target or area. |
| COND | One condition by degree of a save. |
| PERS | Persistent damage through `SpellConditionEffect.PersistentDamageDice`. No test covers persistent damage on a spell-attack hit (unverified). |
| VAR | Action-count variants through `CostVariants`. |

New lanes this rank needs (rank 1 probably needs DMG+, COND+, FX, CTR and RXN too):

| Lane | Spells | Needed in Core | Anchor |
| --- | --- | --- | --- |
| DMG+ | 6 | Second damage type, splash, one ray per action at different targets, 2-round charge (Inner Radiance Torrent). Same as "multi-component spell damage" in `sorcerer-coverage.md`. | `SpellDefinition`, `SpellCastAction.ApplyDamageToTarget` |
| COND+ | 2, plus riders on about 8 | Several conditions per degree, and a condition that lasts while persistent damage runs (Sticky Fire, Fungal Infestation, Acid Grip speed penalty). | `SpellConditionEffect` |
| FX (spell effect) | 42 | A spell-owned effect on a creature, outside the closed `Condition` enum: status bonuses, resistances, temp HP, senses (`VisionType`, tremorsense), speeds (climb, swim), granted attacks, end on Dismiss or duration, fixed heightening table. Same as "timed status effects" in `sorcerer-coverage.md`. | New `Spellcasting/SpellEffect*.cs`; reuse `EncounterEffectSet`/`ModifierStack` (named in `sorcerer-coverage.md`; I did not open them) |
| ZONE | 25 | Spell-owned grid areas with duration: difficult terrain, concealment, light, darkness, enter or turn-start saves, damage, Dismiss. `TileEffectData` has the flags, but Core lacks a runtime registry and the host lacks a manager. | New Core zone registry feeding the `TileEffectRules` delegates |
| SUS | 11 | `SustainEffect` subclasses: repeat attack (Spiritual Armament), move and damage (Floating Flame), repeat area (Animated Assault), Raise a Shield (Dancing Shield), move a zone. | `Spellcasting/SustainEffect.cs` |
| CTR | 14 | Counteract against a spell effect, condition or affliction. Every effect must carry its source rank and DC. Dispel Magic, Clear Mind, Sound Body, Sure Footing, Cleanse Affliction, and See the Unseen / Revealing Light against invisibility. | `CounteractCheck` plus FX/ZONE records |
| OBJ | 14 | Target an object or a held or worn item (Heat Metal, Shatter, Knock, Blazing Armory, Fireproof). | Targeting, `ItemRules` |
| RXN | 6 | Cast a spell as a reaction to a trigger: damaged by piercing/slashing/bleed, ally hit by a Strike, ally Strides, ally makes a ranged Strike, mental effect on you. | `ReactionEvents` |
| FORM | 6 | Battle form stat override (Animal Form: AC, attack bonus, temp HP, form attacks, speeds) and size change (Enlarge and Shrink through `SizeChangeRules`). | `TransformationRules`, `SizeChangeRules` |
| SUMMON | 5 | Add a minion mid-encounter, minion trait, command actions, stat block from the bestiary pack (Summon Elemental), illusory creature, ghostly carrier. | `TurnManager`, `EncounterCompanions` |
| MOVE | 6 | Spell-driven forced movement, and maneuvers rolled with a spell attack (Telekinetic Maneuver: Disarm, Shove, Reposition, Trip). | `ForcedMovementExecutor` |
| STEALTH | 2 | Invisibility that ends on a hostile action; hiding in plant form. | Invisible and Undetected conditions |
| REDIR | 2 | Redirect damage or attacks (Share Life split, Mirror Image images). | Damage pipeline |
| CONT | 3 | Grant a one-shot action or reaction until used (Instant Armor, Lucky Number, Summoner's Precaution). | Action grants |
| AFFL | 3 | Disease and curse stages from a spell. `AfflictionConditionEffect` exists; I did not check whether a spell can use it. | `Conditions/AfflictionConditionEffect.cs` |
| INFO | 5 | Return information to the player (Augury, Status, Guiding Star). | Host presenter over a Core result |
| EXPL | 28 | Cast outside encounters; the effect is stored as a party or world flag with a duration. | New Core exploration effect record, host consumer |
| COMP | 5 | Needs an eidolon, animal companion or familiar. | Companion support |

Blocking-lane tally (first new lane per spell): FX 34, ZONE 21, EXPL 18, OBJ 12, CTR 7, DMG+ 6, SUS 6, FORM 5, RXN 5, SUMMON 5, CONT 3, AFFL 2, COND+ 2, INFO 2, REDIR 2, STEALTH 1, COMP 1, MOVE 1, none 10.

## 4. Spell table

Traditions: A arcane, D divine, O occult, P primal. Actions: R is a reaction; 2/3/2rd means 2 actions, 3 actions, or two rounds. Heightening: `+N` is an interval, `fixed` lists the ranks. Blocking is the first lane in the row that Core lacks. Notes marked "unverified" come from memory of the rules, not from the pack text.

| Id | Name | Trad | Actions | Lanes | Heighten | Status | Size | Blocking | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| acid-arrow | Acid Arrow | AP | 2 | DMG PERS | +2 | Host preset (partial) | S | - | Legacy (CRB). Preset lacks the persistent acid and uses 30 ft range, pack says 120 ft. |
| acid-grip | Acid Grip | AP | 2 | DMG PERS FX MOVE | +2 | Missing | M | FX | Speed -10 while persistent runs; success pushes 5 ft, failure up to 10 ft (unverified exact distances). |
| advanced-scurvy | Advanced Scurvy | DP | 2 | AFFL COND | - | Missing | M | AFFL | Disease stages. Success = enfeebled 1. |
| albatross-curse | Albatross Curse | OP | 2 | FX | - | Missing | M | FX | +1 circumstance to attacks vs target for allies within 30 ft; target can spend an action to kill it then save. |
| animal-form | Animal Form | P | 2 | FORM | - | Missing | L | FORM | Battle form: AC 16+level, temp HP 5, form attacks, speeds, senses. |
| animal-messenger | Animal Messenger | P | 1 minute | EXPL | - | Missing | S | EXPL | 1-minute cast. Narrative message delivery. |
| animated-assault | Animated Assault | AO | 2 | DMG SUS ZONE | +2 | Missing | M | SUS | Burst damage, first Sustain each round repeats lower damage. |
| animus-mine | Animus Mine | O | 2 | FX RXN | +1 | Missing | M | FX | Triggers on a magical mental effect against the caster. |
| ash-cloud | Ash Cloud | AP | 3 | ZONE | +1 | Missing | M | ZONE | Legacy (SoM). Turn-start Fortitude damage, smell blocked, difficult for fliers. |
| augury | Augury | DO | 10 minutes | INFO EXPL | - | Missing | S | INFO | Gift: Draconic (divine), Harrow. 10-minute cast. Weal/woe answer; needs a GM-answer table per location. |
| befitting-attire | Befitting Attire | AO | 2 | EXPL | fixed 4,5 | Missing | S | EXPL | Legacy (SoM). Cosmetic illusion; social bonus only if the host has social scenes. |
| blazing-armory | Blazing Armory | ADP | 2 | FX OBJ | - | Missing | M | FX | Creates a +1 striking fire weapon in a free hand. |
| blazing-bolt | Blazing Bolt | AP | 1-3 | DMG VAR DMG+ | - | Missing | S | DMG+ | Gift: Draconic (arcane). 1-3 actions, one ray per action, different targets. Needs multi-target attack variants (Force Barrage pattern, unverified). |
| blistering-invective | Blistering Invective | O | 2 | PERS COND | +2 | Missing | S | - | Persistent fire on save; crit fail adds frightened. +4 save if no shared language. |
| blood-vendetta | Blood Vendetta | ADO | R | RXN PERS COND | +2 | Missing | M | RXN | Gift: Draconic (occult). Reaction when damaged by piercing/slashing/bleed. Fail: weakness 1 to piercing+slashing (unverified). |
| blur | Blur | AO | 2 | FX | - | Missing | S | FX | Concealed for 1 minute (Concealed condition exists). |
| brand-the-impenitent | Brand the Impenitent | D | 2 | FX | - | Missing | M | FX | Legacy (Gods & Magic). Needs deity/faith on the caster. |
| brine-dragon-bile | Brine Dragon Bile | AP | R | RXN PERS | +2 | Missing | S | RXN | Reaction spell attack, persistent acid. |
| burrow-ward | Burrow Ward | AP | 2 | ZONE | - | Missing | S | ZONE | Blocks burrowing; only matters if burrowers exist. |
| calm | Calm | DO | 2 | COND SUS | - | Missing | M | SUS | Gift: Nymph, Psychopomp. Uses the existing Calmed condition; incapacitation trait; sustained area. |
| cauterize-wounds | Cauterize Wounds | ADP | 2 | FX | - | Missing | S | FX | 1 fire damage then assisted bleed flat check; repeatable action during duration. |
| charitable-urge | Charitable Urge | ADO | 2 | COND FX | - | Missing | M | FX | Fail: forced to hand over an item next turn. Needs AI compulsion hook. |
| clad-in-metal | Clad In Metal | ADP | 2 | OBJ | - | Missing | S | OBJ | Item counts as cold iron/silver for 1 minute; needs material-weakness checks on weapons. |
| claws-of-the-otter | Claws of the Otter | DP | 2 | FX | - | Missing | S | FX | Grants claw unarmed attack (TransformationRules can grant unarmed attacks) and swim bonus. |
| cleanse-affliction | Cleanse Affliction | DOP | 2 | CTR AFFL | - | Missing | M | CTR | Reduce stage / counteract affliction. |
| cleanse-air | Cleanse Air | ADP | 2 | ZONE CTR | fixed 3,4,6,9 | Missing | S | ZONE | Removes inhaled poisons/clouds in area. |
| clear-mind | Clear Mind | DOP | 2 | CTR | - | Missing | M | CTR | Counteract mental conditions (frightened, fascinated, confused, etc.). |
| create-food | Create Food | ADP | 1 hour | EXPL | - | Missing | S | EXPL | Gift: Genie (janni). 1-hour cast. Adds rations to party supplies. |
| dancing-shield | Dancing Shield | ADOP | 2 | SUS FX | fixed 4 | Missing | M | SUS | Shield Raises for the target each Sustain; heightened 4 Shield Block reaction. |
| darkness | Darkness | ADOP | 3 | ZONE CTR | - | Missing | M | ZONE | Gift: Shadow. Darkness zone (TileEffectType.Darkness exists); suppresses light of its rank or lower. |
| darkvision | Darkvision | ADOP | 2 | FX | fixed 3 | Missing | S | FX | Grant VisionType.Darkvision for 1 hour (heightened 3: self, until preparations). |
| deafness | Deafness | ADOP | 2 | COND | - | Missing | S | - | Deafened exists. Per-degree durations. |
| death-knell | Death Knell | DO | 2 | DMG FX | - | Missing | S | FX | Legacy (CRB). Kill a dying creature, gain temp HP and +1 item to attacks/damage (unverified). |
| dismantle | Dismantle | AP | 2 | OBJ EXPL | - | Missing | S | OBJ | Broken object to pieces. |
| dispel-magic | Dispel Magic | ADOP | 2 | CTR | - | Missing | L | CTR | Gift: Imperial. Counteract one spell effect or item. Needs every effect to carry rank, DC and source. |
| elemental-zone | Elemental Zone | AP | 2 | ZONE | - | Missing | M | ZONE | +2 status per die to chosen element's spells in zone (unverified wording). |
| embed-message | Embed Message | AO | 2 | EXPL | - | Missing | S | EXPL | Triggered illusion message. |
| empty-pack | Empty Pack | AO | 2 | EXPL OBJ | fixed 4 | Missing | S | EXPL | Contents of a container undetected. |
| enhance-victuals | Enhance Victuals | DP | 1 minute | EXPL | - | Missing | S | EXPL | Legacy (CRB). Purify food/water. |
| enlarge | Enlarge | AP | 2 | FORM FX | fixed 6 | Missing | M | FORM | Gift: Demonic, Genie (ifrit). SizeChangeRules exists. +reach, +2 status melee damage, clumsy 1. Heightened 6: Huge. |
| entangling-flora | Entangling Flora | AP | 2 | ZONE COND | - | Missing | M | ZONE | Difficult terrain zone, turn-start Reflex, -10 speed / immobilized. |
| environmental-endurance | Environmental Endurance | ADP | 10 minutes | EXPL | - | Missing | S | EXPL | Ignore severe heat/cold until preparations. |
| everlight | Everlight | ADOP | 3 | OBJ ZONE | - | Missing | S | OBJ | Permanent light on a gem; light radius on the grid. |
| expeditious-excavation | Expeditious Excavation | AP | 2 | ZONE MOVE | - | Missing | M | ZONE | Digs a pit; creatures save or fall. |
| exploding-earth | Exploding Earth | AP | 2 | DMG DMG+ COND | +2 | Missing | M | DMG+ | Spell attack plus splash; crit hit forces Fortitude or prone. Needs splash damage on spells. |
| extract-poison | Extract Poison | AP | 2 | OBJ CTR | - | Missing | S | OBJ | Legacy (SoM). |
| faerie-fire | Faerie Fire | DOP | 2 | ZONE COND | - | Missing | S | ZONE | Legacy (CRB). Replaced by Revealing Light in the Remaster. |
| false-vitality | False Vitality | AO | 2 | FX | - | Missing | S | FX | 10 temp HP, +3 per rank. Core has temp HP on characters (used by some actions). |
| falsify-heat | Falsify Heat | AP | 2 | EXPL FX | fixed 3 | Missing | S | EXPL | Thermal-sense illusion. |
| fear-the-sun | Fear the Sun | ADOP | 2 | COND | fixed 6 | Missing | S | - | Dazzled by degree, temporary immunity 1 minute (TemporaryImmunityRules exists). |
| feast-of-ashes | Feast of Ashes | AOP | 3 | AFFL COND | +1 | Missing | M | AFFL | Fatigued + daily damage curse; mostly out-of-combat. |
| feral-shades | Feral Shades | P | 2 | DMG DMG+ | +1 | Missing | S | DMG+ | Legacy (SoM). Cone, two damage types, extra vs prone/bleeding. Needs split damage types. |
| final-sacrifice | Final Sacrifice | ADOP | 2 | DMG SUMMON | +1 | Missing | M | SUMMON | Requires a minion target you control. |
| fireproof | Fireproof | ADP | 1 minute | OBJ | - | Missing | S | OBJ | Item fire resistance. |
| flame-wisp | Flame Wisp | AP | 2 | FX | +2 | Missing | M | FX | Legacy (SoM). On-Strike-hit rider and fire-spell regen. |
| floating-flame | Floating Flame | AP | 2 | DMG SUS ZONE | +1 | Missing | M | SUS | Gift: Diabolic. Movable flame, damage on path once per round. |
| frog-tongue | Frog Tongue | P | 2 | DMG COND FX | +1 | Missing | M | FX | Fail: tethered off-guard, can't leave tongue reach. |
| fungal-hyphae | Fungal Hyphae | P | 2 | FX | - | Missing | S | FX | Imprecise tremorsense near plants; ends on move. |
| fungal-infestation | Fungal Infestation | P | 2 | PERS COND | +2 | Missing | S | - | Persistent poison; sickened while it runs (unverified). |
| gecko-grip | Gecko Grip | AP | 2 | FX | - | Missing | S | FX | Climb Speed = land Speed. |
| gentle-breeze | Gentle Breeze | DOP | 2 | ZONE EXPL | +2 | Missing | S | ZONE | Medicine bonus, affliction save bonus, 10 HP after duration. |
| ghostly-carrier | Ghostly Carrier | AO | 2 | SUMMON | - | Missing | M | SUMMON | Delivers touch spells at range. Destroyed by any damage. |
| ghoulish-cravings | Ghoulish Cravings | DO | 2 | COND | - | Missing | S | - | Sickened that can't drop below 1 without eating meat. |
| guiding-star | Guiding Star | DP | 2 | EXPL INFO | - | Missing | S | EXPL | Legacy (SoM). Locate a known creature. |
| heat-metal | Heat Metal | AP | 2 | OBJ DMG PERS | +1 | Missing | M | OBJ | Legacy (APG). Targets worn/held metal; drop to end. |
| helpful-reload | Helpful Reload | ADO | R | RXN | - | Missing | S | RXN | Reloads an ally's weapon on their ranged Strike. |
| helpful-wood-spirits | Helpful Wood Spirits | AP | 2 | ZONE SUS | - | Missing | M | ZONE | Spirits do one chosen task per round (unverified options). |
| hidebound | Hidebound | AP | R | RXN FX | - | Missing | S | RXN | Reaction: physical resistance 5 until next turn. |
| humanoid-form | Humanoid Form | AOP | 2 | FORM EXPL | - | Missing | M | FORM | Polymorph disguise, +Deception; no stat block change. |
| ignite-fireworks | Ignite Fireworks | AP | 2 | DMG DMG+ COND | +2 | Missing | S | DMG+ | Legacy (SoM). Split fire+sonic, dazzled/deafened on fail. |
| illusory-creature | Illusory Creature | AO | 2 | SUMMON SUS | - | Missing | L | SUMMON | Illusory creature that can attack; disbelief. |
| inner-radiance-torrent | Inner Radiance Torrent | DO | 2/3/2rd | DMG VAR COND DMG+ | +1 | Host preset (partial) | M | DMG+ | Legacy (SoM). Preset bugs: spirit instead of force, no crit-fail blinded, no 3-action/2-round variants. |
| instant-armor | Instant Armor | ADOP | 10 minutes | CONT | - | Missing | M | CONT | Store armor; Armor Up! action restores it. |
| invisibility | Invisibility | AO | 2 | STEALTH | - | Missing | M | STEALTH | Gift: Genie (jaathoom). Invisible for 10 minutes, ends on hostile action. Heightened 4 (unverified) keeps it. |
| iron-gut | Iron Gut | AP | 2 | EXPL | - | Missing | S | EXPL | Legacy (Gods & Magic). Hidden storage. |
| knock | Knock | AO | 2 | OBJ EXPL | - | Missing | S | OBJ | +4 status to open; counteract magical locks. |
| laughing-fit | Laughing Fit | AO | 2 | COND+ | - | Missing | S | COND+ | Gift: Fey. No reactions; fail slowed 1; crit fail prone + no actions 1 round. Sustained. |
| lock-item | Lock Item | AP | 2 | OBJ COND | +1 | Missing | S | OBJ | Held item fused; Disarm DC raise. |
| loose-times-arrow | Loose Time's Arrow | AOP | 2 | FX | - | Missing | S | FX | Quickened (exists) limited to Step/Stride, up to 6 creatures. |
| lucky-number | Lucky Number | ADO | 10 minutes | CONT | - | Missing | S | CONT | Legacy (SoM). Pre-rolled d20 substitution reaction. |
| magnetic-attraction | Magnetic Attraction | AP | 2 | OBJ MOVE | - | Missing | M | OBJ | Pull up to 10 metal objects; disarm-like check vs held items. |
| magnetic-repulsion | Magnetic Repulsion | AP | 2 | FX ZONE | - | Missing | M | FX | Penalty to metal attacks vs you, adjacent difficult terrain for metal armor. |
| marvelous-mount | Marvelous Mount | ADOP | 10 minutes | SUMMON EXPL | - | Missing | M | SUMMON | Mount for travel; combat use limited (unverified). |
| mimic-undead | Mimic Undead | DO | 2 | FX EXPL | - | Missing | S | FX | Legacy (SoM). |
| mirror-image | Mirror Image | AO | 2 | REDIR | - | Missing | M | REDIR | Legacy (CRB). Attacks may hit images instead. |
| mist | Mist | AP | 3 | ZONE | - | Missing | S | ZONE | Concealment zone (TileEffectType.Concealment exists). |
| noise-blast | Noise Blast | ADO | 2 | DMG COND | +1 | Missing | S | - | Burst basic Fortitude sonic, deafened on fail. Data-driven today. |
| oaken-resilience | Oaken Resilience | AP | 2 | FX | - | Missing | S | FX | Resist bludgeoning/piercing, weakness fire (DefenseProfile.AddResistance exists). |
| one-with-plants | One with Plants | P | 2 | FORM STEALTH | - | Missing | M | FORM | Become a plant; hide/disguise. |
| paranoia | Paranoia | O | 2 | COND FX | fixed 6 | Missing | M | FX | Target treats no one as an ally. Needs ally-status override for AI and flanking. |
| pave-ground | Pave Ground | AP | 2 | ZONE CTR | - | Missing | S | ZONE | Removes difficult terrain in a line. |
| peaceful-rest | Peaceful Rest | ADOP | 2 | EXPL | fixed 5 | Missing | S | EXPL | Corpse preservation. |
| penumbral-disguise | Penumbral Disguise | AO | 2 | FX | - | Missing | S | FX | +1 Stealth to Hide in dim/darkness, Seek DC to identify. |
| persistent-servant | Persistent Servant | AO | 1 minute | EXPL | - | Missing | S | EXPL | Legacy (SoM). Repeated chore. |
| phantasmal-treasure | Phantasmal Treasure | AO | 2 | COND FX | - | Missing | M | FX | Fascinated / compelled to move toward treasure. |
| phantom-crowd | Phantom Crowd | AO | 2 | ZONE SUS | - | Missing | M | ZONE | Legacy (SoM). Crowd is difficult terrain, Sustain to move. |
| propulsive-breeze | Propulsive Breeze | AP | R | RXN MOVE | - | Missing | S | RXN | Ally moves 15 ft more after Stride/Leap. |
| quench | Quench | P | 2 | DMG ZONE CTR | +1 | Missing | M | ZONE | Legacy (APG). Damage fire creatures, counteract one fire effect. |
| radiant-field | Radiant Field | ADOP | 3 | ZONE COND | - | Missing | M | ZONE | Bright light; light-blindness saves. |
| rapid-adaptation | Rapid Adaptation | P | 2 | FX COMP | - | Missing | S | FX | Legacy (SoM). Target must be your companion or eidolon. |
| reapers-lantern | Reaper's Lantern | DOP | 2 | ZONE FX | - | Missing | M | ZONE | Emanation: living -1 vs void? undead lose void healing (unverified detail). |
| resist-energy | Resist Energy | ADOP | 2 | FX | fixed 4,7 | Missing | S | FX | Gift: Elemental, Wyrmblessed. Resistance 5 to one energy; heightened 4/7 more resistance and targets. |
| restoration | Restoration | DOP | 1 minute | CTR | - | Missing | M | CTR | Legacy (CRB). Replaced by Clear Mind/Sound Body/Cleanse Affliction. |
| revealing-light | Revealing Light | ADOP | 2 | ZONE COND CTR | - | Missing | M | ZONE | Gift: Genie (jabali). Dazzled, no concealed/invisible -> concealed; counteract invisibility (unverified). |
| rubble-step | Rubble Step | AP | 2 | ZONE FX | - | Missing | S | ZONE | Leaves difficult terrain behind the target for 2 rounds. |
| see-the-unseen | See the Unseen | ADO | 2 | FX CTR | - | Missing | S | FX | Gift: Phoenix, Undead. See invisible as concealed; counteract invisibility/illusions on sight (unverified). |
| shape-wood | Shape Wood | AP | 2 | OBJ EXPL | - | Missing | S | OBJ | Reshape wood. |
| share-life | Share Life | D | 2 | REDIR | - | Missing | M | REDIR | Split target's HP damage with the caster. |
| shatter | Shatter | OP | 2 | OBJ DMG | +1 | Missing | S | OBJ | Gift: Draconic (primal). Damage an unattended object, ignore low Hardness. |
| shrink | Shrink | AP | 2 | FORM | fixed 6 | Missing | S | FORM | SizeChangeRules to Tiny. |
| silence | Silence | DO | 2 | FX COND | - | Missing | M | FX | Target makes no sound; heightened 4 (unverified) area. |
| slough-skin | Slough Skin | AP | 2 | FX | - | Missing | S | FX | Persistent acid flat check 5, save bonus vs contact. |
| sonata-span | Sonata Span | O | 2 | ZONE SUS MOVE | - | Missing | M | ZONE | Legacy (SoM). Bridge path. |
| sound-body | Sound Body | DOP | 2 | CTR | - | Missing | M | CTR | Counteract physical conditions (enfeebled, clumsy, sickened...). |
| speak-with-animals | Speak with Animals | P | 2 | EXPL | - | Missing | S | EXPL | Dialogue unlock. |
| spirit-sense | Spirit Sense | DO | 2 | FX INFO | - | Missing | S | FX | Sense haunts/spirits. |
| spiritual-armament | Spiritual Armament | DO | 2 | DMG SUS | +2 | Missing | M | SUS | Gift: Aesir, Angelic. Spell attack with weapon's damage type; Sustain repeats. |
| spiritual-weapon | Spiritual Weapon | DO | 2 | DMG SUS | +2 | Missing | M | SUS | Legacy (CRB). Replaced by Spiritual Armament. |
| splinter-volley | Splinter Volley | AP | 2-3 | DMG VAR PERS DMG+ | +2 | Missing | S | DMG+ | 2 or 3 actions, one or two targets, bleed on crit. |
| spys-mark | Spy's Mark | AO | 3 | EXPL INFO | - | Missing | S | EXPL | Legacy (Firebrands). Remote viewing. |
| status | Status | DOP | 2 | INFO | fixed 4 | Missing | S | INFO | Know target's HP state/location. |
| steel-fortifications | Steel Fortifications | AP | 3 | ZONE | - | Missing | M | ZONE | Up to three cover structures (cover helpers exist). |
| sticky-fire | Sticky Fire | AP | 2 | DMG PERS COND+ | +2 | Missing | S | COND+ | Enfeebled 1 until persistent fire ends. Needs a condition linked to the persistent damage. |
| stupefy | Stupefy | AO | 2 | COND | - | Missing | S | - | Gift: Aberrant, Hag. Stupefied 1/2/3 by degree, which the current data model already expresses. |
| sudden-blight | Sudden Blight | DP | 2 | DMG | +1 | Missing | S | - | Burst basic Fortitude void, living only, -2 vs diseased. |
| summon-elemental | Summon Elemental | AP | 3 | SUMMON SUS | - | Missing | L | SUMMON | Minion stat blocks from the bestiary pack, initiative insert, command actions. |
| summoners-precaution | Summoner's Precaution | ADOP | 10 minutes | CONT COMP | - | Missing | S | CONT | Legacy (SoM). Needs an eidolon. |
| summoners-visage | Summoner's Visage | ADOP | 2 | COMP FORM | - | Missing | S | COMP | Legacy (SoM). Needs an eidolon. |
| sure-footing | Sure Footing | DOP | 2 | CTR | - | Missing | S | CTR | Counteract immobilized/grabbed/restrained/slowed effects (unverified list). |
| telekinetic-maneuver | Telekinetic Maneuver | AO | 2 | MOVE | - | Missing | M | MOVE | Disarm/Shove/Reposition/Trip via spell attack. |
| thermal-remedy | Thermal Remedy | ADP | 1 minute | EXPL | - | Missing | S | EXPL | Warm drink grants cold/heat protection. |
| thundering-dominance | Thundering Dominance | OP | 2 | FX COMP | - | Missing | S | FX | Legacy (SoM). Needs an animal companion or eidolon. |
| timely-tutor | Timely Tutor | AO | 1 | FX COMP | - | Missing | S | FX | Legacy (SoM). Eidolon or familiar. |
| translate | Translate | ADO | 2 | EXPL | fixed 4 | Missing | S | EXPL | Language unlock. |
| tremorsense | Tremorsense | AOP | 2 | FX | - | Missing | S | FX | Imprecise tremorsense 30 ft. |
| umbral-extraction | Umbral Extraction | AO | 2 | CTR FX | - | Missing | L | CTR | Legacy (SoM). Steal an enemy's spell into a temporary slot. |
| voice-on-the-breeze | Voice on the Breeze | AOP | 2 | EXPL | - | Missing | S | EXPL | Long-range message. |
| vomit-swarm | Vomit Swarm | AOP | 2 | DMG COND | +1 | Missing | S | - | Cone basic Reflex, sickened on fail. |
| warriors-regret | Warrior's Regret | ADO | 2 | FX COND | +2 | Missing | M | FX | Legacy (SoM). Delayed damage per creature it damaged. |
| water-breathing | Water Breathing | ADP | 1 minute | EXPL FX | - | Missing | S | EXPL | Breathe water 1 hour. |
| water-walk | Water Walk | ADP | 2 | FX EXPL | fixed 4 | Missing | S | FX | Gift: Genie (faydhaan). Walk on water. |
| waterproof | Waterproof | AP | 2 | OBJ EXPL | - | Missing | S | OBJ | Item water protection. |
| web | Web | AP | 3 | ZONE COND | fixed 4 | Missing | M | ZONE | Difficult terrain, Escape vs DC, immobilized (Webbed condition exists). |

## 5. Exploration and utility spells: minimal faithful handling

None are skipped. The proposal is one Core record, `ExplorationSpellEffect` (spell id, caster, targets, rank, start time, duration from the pack, payload), plus one host consumer per payload kind. Payloads that matter in combat also register as FX, so they apply when an encounter starts.

| Group | Spells | Minimal faithful handling |
| --- | --- | --- |
| Supplies | create-food, enhance-victuals, thermal-remedy, peaceful-rest | Add to or change party inventory or corpse state. Create Food feeds six Medium creatures (unverified count). |
| Travel and environment | environmental-endurance, water-breathing, water-walk, gecko-grip, marvelous-mount, sonata-span, cleanse-air, gentle-breeze | A party flag with a duration that map and event checks read ("can cross water", "ignores severe cold"). In combat, Water Walk and Gecko Grip add movement types through FX. Gentle Breeze heals 10 HP after 10 minutes in the area. |
| Dialogue and social | speak-with-animals, translate, befitting-attire, humanoid-form, falsify-heat, mimic-undead, penumbral-disguise, iron-gut | A flag that unlocks dialogue options or adds the listed bonus to the matching skill check in text encounters (`TextEncounterCheckResolver` exists). |
| Messages | animal-messenger, embed-message, voice-on-the-breeze | A journal entry or a scripted message delivery. Narrative only. |
| Information | augury, status, guiding-star, spys-mark, spirit-sense | Return a Core result (weal, woe, both or nothing for Augury; HP band and direction for Status) and show it in the log. Augury needs authored answers per decision point, or a default "nothing" result. |
| Objects | knock, dismantle, shape-wood, waterproof, fireproof, empty-pack, clad-in-metal, everlight, extract-poison, shatter | Map interactables get a spell hook. Knock adds +4 to open and counteracts magical locks, Shatter damages objects with Hardness, Everlight places a light source. |
| Servants | persistent-servant, helpful-wood-spirits | Out of combat, a flavour task with no mechanics. In combat, Helpful Wood Spirits is a ZONE with one chosen effect per round. |
| Contingency | lucky-number, instant-armor, summoners-precaution | Cast during daily preparations, then carried into the next encounter as a CONT grant. |
| Detection | darkvision, see-the-unseen, tremorsense, fungal-hyphae | FX that sets `VisionType` or adds an imprecise sense. These matter in combat only once lighting and invisibility are wired. |

## 6. Proposed parallel batches

Each batch owns its files. Every batch adds its spells to its own catalog file under `F:\dev\Pf2e.Core\Pf2e.Core\Spellcasting\Catalog\Rank2\` (one file per batch) and its tests under `Pf2e.Core.Tests\Spells\Rank2\<Batch>Tests.cs`. The shared registry (the Core catalog proposed in `sorcerer-coverage.md` section 4) gets one line per batch, so either merge it last or give it to one batch.

| Batch | Lane work (Core files owned) | Spells | Depends on |
| --- | --- | --- | --- |
| B0 Catalog home | Registry by pack id, fixed-heightening table on `SpellDefinition` (`Spellcasting/SpellDefinition.cs`, `Spellcasting/Catalog/*`) | None, plumbing only | The rank-1 decision on catalog shape |
| B1 Data spells | Fix the host presets and move them to Core (`Catalog/Rank2/Damage.cs`) | acid-arrow, blistering-invective, deafness, fear-the-sun, ghoulish-cravings, noise-blast, stupefy, sudden-blight, vomit-swarm, acid-grip and brine-dragon-bile data (11) | B0 |
| B2 DMG+ and COND+ | `SpellCastAction.ApplyDamageToTarget`, `SpellConditionEffect` | blazing-bolt, splinter-volley, exploding-earth, feral-shades, ignite-fireworks, inner-radiance-torrent, sticky-fire, fungal-infestation, laughing-fit, heat-metal damage (10) | B0, and the rank-1 owner of DMG+ |
| B3 FX | New `Spellcasting/SpellEffect*.cs` | resist-energy, blur, false-vitality, oaken-resilience, darkvision, tremorsense, gecko-grip, claws-of-the-otter, loose-times-arrow, slough-skin, penumbral-disguise, albatross-curse, magnetic-repulsion, cauterize-wounds and the other FX-blocked rows (about 34) | B0 |
| B4 ZONE | New `Spellcasting/SpellZone*.cs`, and a host zone manager in `ungilded/scripts/combat/` | mist, darkness, entangling-flora, web, radiant-field, revealing-light, ash-cloud, faerie-fire, elemental-zone, burrow-ward, pave-ground, rubble-step, steel-fortifications, cleanse-air, gentle-breeze, reapers-lantern, quench, expeditious-excavation (about 21) | B0 |
| B5 SUS | `Spellcasting/Sustain/*.cs` | spiritual-armament, spiritual-weapon, floating-flame, animated-assault, dancing-shield, calm, phantom-crowd, helpful-wood-spirits (8) | B4 for moving areas |
| B6 CTR | Callers of `Utilities/CounteractCheck.cs`; rank and DC on FX and ZONE records | dispel-magic, clear-mind, sound-body, sure-footing, cleanse-affliction, restoration, umbral-extraction, plus the counteract riders on knock, pave-ground, quench, darkness, see-the-unseen, revealing-light | B3, B4 |
| B7 RXN and CONT | Spell reaction triggers through `ReactionEvents`; one-shot action grants | blood-vendetta, brine-dragon-bile, hidebound, helpful-reload, propulsive-breeze, animus-mine, instant-armor, lucky-number, summoners-precaution (9) | B3 |
| B8 FORM and STEALTH | Battle-form extension of `TransformationRules`, `SizeChangeRules` | animal-form, enlarge, shrink, humanoid-form, one-with-plants, summoners-visage, invisibility (7) | B3 |
| B9 SUMMON, MOVE, REDIR | Mid-encounter minions, spell forced movement, damage split | summon-elemental, illusory-creature, ghostly-carrier, final-sacrifice, marvelous-mount, telekinetic-maneuver, magnetic-attraction, acid-grip push, share-life, mirror-image (10) | B3 |
| B10 OBJ, EXPL, INFO | Item targeting, `ExplorationSpellEffect`, host presenters | The section 5 lists (about 32) | B3 |

B1, B3 and B4 can start together once B0 lands. B2 should wait for whoever owns DMG+ at rank 1.

## 7. Host preset errors at rank 2

- `PresetSpells.cs` `BuildAcidArrow`: no `(floor(rank/2))d6` persistent acid, and `AttackSpell` sets range 30 where the pack says 120 ft. Acid Arrow is legacy; the Remaster spell is Acid Grip.
- `BuildInnerRadianceTorrent`: damage type is Spirit where the pack says force. The crit-fail blinded 1 round, the 3-action 120 ft line and the 2-round charge are missing. Legacy (Secrets of Magic).
- `BuildScorchingRay`: not in the pack. Blazing Bolt replaces it and fires up to three rays.

## 8. Open questions

Should the 32 legacy spells (`remaster: false`) be in scope? Five have direct Remaster replacements: acid-arrow (Acid Grip), faerie-fire (Revealing Light), restoration (Clear Mind, Sound Body, Cleanse Affliction), spiritual-weapon (Spiritual Armament) and death-knell. The other 27 come from books that were never remastered (Secrets of Magic, APG, Gods & Magic).

Should a Sorcerer with no eidolon, companion or minion be offered spells that need one (rapid-adaptation, summoners-visage, summoners-precaution, thundering-dominance, timely-tutor, final-sacrifice)? The rules let you learn them, but they do nothing.

Does Ungilded have an exploration layer that a party flag can hook into (travel, rations, locked doors, NPC dialogue)? The section 5 handling depends on it.

Is lighting wired in combat? Darkness, Darkvision, Radiant Field, Revealing Light and Everlight matter only if the host sets `LightingRules.TileLightLevelProvider`.

Should Summon Elemental build its stat blocks from the bestiary pack through `CreatureFactory`, or should minions be hand-authored?

Who owns DMG+, COND+, FX and CTR? Rank 1 needs them too, and one owner across ranks avoids two designs.

# Executable spell presentation audit

Snapshot: 2026-10-29, before the next coverage expansion. Counts describe source registrations and mappings at the start of this audit. They do not describe visual acceptance.

## Scope and counts

Core's `SpellCatalog.EnsureInitialized` invokes registration partials containing 405 distinct canonical spell factories: 326 direct string registrations and 79 entries in the four exploration registration tables. Every counted factory is connected to an invoked partial. Imported pack entries without such a registration are excluded. All 405 have base ranks 0 through 3; rank copies are excluded. Rank 0 denotes Core's cantrip representation.

The initial Ungilded `SpellVfxCatalog` has 91 canonical profiles, all present among those 405 registrations. It leaves 314 registered IDs without a profile. This is a catalog denominator, not a claim that 405 spells are available in combat or selectable by each hero. Exploration-only spells, focus grants, rarity, traditions, school curricula, spellbook contents and slot availability impose separate restrictions.

`PresetSpells.Canonical()` constructs 30 base preparations: 27 catalog entries plus host Heal, Harm and Sudden Bolt. Only 14 of those 30 runtime IDs resolve to an initial VFX profile. The 16 misses are `embed-message`, `levitate`, `blazing-bolt`, `splinter-volley`, `noise-blast`, `force-bolt`, `fireball`, `lightning-bolt`, `slow`, `holy-light`, `admonishing-ray`, `bone-spray`, `agonizing-despair`, `preset-heal`, `freeplay-harm` and `freeplay-sudden-bolt`. Some are utility spells; the count deliberately does not call all 30 combat attacks.

## Runtime identity gap

`PresetSpells.EnsureRegistered` calls `DivineSpellCatalog.Heal("preset-heal")` and `Harm("freeplay-harm")`. Core stores that argument in `SpellCastAction.SpellId`. Their shared definitions preserve `HealIdentity` and `HarmIdentity`, plus the `VitalityVoid` discriminator. `SpellDefinition` has no separate string `Id` that normalizes them.

`SpellVfxPlan.From` passes `context.SourceAction.SpellId` into `SpellVfxCatalog.Find`. Find strips `-rank-N` and applies only Core's aliases. Core registers `heal` and `harm` without the host aliases. Therefore the host preparations, including heightened copies, miss the profiles even though canonical harness casts have effects. `freeplay-sudden-bolt` also misses. It is a host rank-2 Arcane/Primal Reflex spell dealing electricity damage. `force-bolt` is now a registered Core focus spell; the comment in `PresetSpells` saying it remains a host definition is stale.

## Freeplay reachability

`FreeplaySpellbook.Catalog()` combines the following sources and removes duplicates by base ID:

- Executable, non-focus cantrips with traditions and rarity other than rare, drawn from `SpellDatabase.Catalog()`.
- Non-focus registered preset spells and four utility-cantrip aliases.
- Core spells with an exploration profile and traditions.
- Implemented non-focus wizard curriculum spells with traditions, including branch curricula.

`Eligible` then checks tradition or deity grants, the wizard's book, available slots, gift reservations and curriculum restrictions. `Pool` needs an assigned slot. The freeplay level cap is 10, so current slots reach rank 5; the audit concerns implemented base spells through rank 3 and their heightening. These filters mean the source union is not an exact count of choices on any one saved hero.

Focus spells are granted separately and excluded from that ordinary pool. The UI lists granted focus preparations from `LeveledSpells`. Core supplies 13 initial wizard-school spells, 10 initial bloodline spells in Focus1, 11 advanced bloodline spells in Focus2, Angelic Halo in Aura1, and 13 domain spells. These 48 canonical focus definitions had no initial VFX profiles. Grant access still depends on school, bloodline, domain and feature choices.

Host class actions add another denominator. `ClassMagic.Build` constructs spell actions for `clinging-ice` and `amped-daze`; both are unmapped. `act-together-arc` is another constructed spell ID. Several apparent spells, including Lay on Hands and Cornucopia, execute direct health changes in `ClassAction` rather than a `SpellCastAction`. Mapping their names alone cannot make `SpellVfxPlan` observe them. Life Boost is excluded from WayfarerFeature's ordinary action grant. These host actions are excluded from the 405 Core count.

## First expansion batches

A = Arcane, D = Divine, O = Occult, P = Primal. Rank and tradition values below come from generated Core metadata and the handwritten Dmg4 definitions; event meanings come from their rule implementations. Each spell needs its own staged animation. Shared geometry helpers can supply parts.

| ID | Base rank | Traditions | Event and presentation requirement |
| --- | --- | --- | --- |
| `blazing-bolt` | 2 | A/P | Ranged fire attacks; separate hot bolts and target contacts, preserving chosen recipients |
| `splinter-volley` | 2 | A/P | Piercing wood projectiles; narrow splinter trajectories and fragment contacts |
| `noise-blast` | 2 | A/D/O | Sonic burst; compression followed by expanding pressure fronts |
| `fireball` | 3 | A/P | Radial fire explosion; short hot core, expanding flame and ember release |
| `lightning-bolt` | 3 | A/P | Electricity along a line; authoritative line direction and contacts, distinct from Arc's branching links |
| `slow` | 3 | A/O/P | Action suppression; temporal drag or staggered arrest, without a fear-eye cue |
| `holy-light` | 3 | D/P | Holy fire ray with extra spirit damage against unholy targets; narrow burning strike and radiating fire |
| `admonishing-ray` | 1 | A/D | Nonlethal bludgeoning spell attack; precise ray contact and brief arrest shape |
| `bone-spray` | 2 | A/D/P | Piercing cone plus persistent bleed; bone shards fan outward, then settle |
| `agonizing-despair` | 3 | A/D/O | Mental damage and frightened by Will result; tightening oppressive shape with a fear cue |
| `force-bolt` | 1 focus | School grant | Force hit from the Battle Magic wizard; precise bolt and compact compression |
| `freeplay-sudden-bolt` | 2 | A/P | Downward electricity strike; vertical discharge distinct from Lightning Bolt's line |

Follow with support and movement events, then focus grants. Support candidates include `resist-energy`, `blur`, `false-vitality`, `haste`, `heroism`, `clear-mind`, `sound-body`, `sure-footing` and `cleanse-affliction`. Movement candidates include `levitate`, `telekinetic-maneuver`, `gravity-well` and `warping-pull`. Persistent zones, walls, summons and forms need lifecycle presentation as well as a cast animation; a one-shot recolor does not cover their continuing state.

## Semantic corrections within the 91 profiles

| Existing assignment | Why it is misleading | Required distinction |
| --- | --- | --- |
| `spirit-link` uses Sacred Beasts wings | Rank-1 D/O Spirit Link transfers HP from caster to another creature on cast and caster turns | Gentle circulation or a bond cue; no hostile sweep |
| `warp-step` uses force impact | Rank-0 A/O spell grants +5-foot Speed for this turn and two Strides | Footfall acceleration, with no false teleport or hit |
| `jump` uses force impact | Rank-1 A/P movement spell | Launch and landing motion driven by the resolved move |
| `conductive-weapon` uses electric attack | Rank-1 A/P weapon enhancement | Charge accumulating around the weapon or recipient, without an attack discharge |
| `infuse-vitality` uses vitality strike | Rank-1 D weapon/attack enhancement | Vitality settling into the recipient's attacks |
| `sleep`, `charm`, `command`, `daze`, `fear` share mental eye | Their events differ even where all are mental effects | Separate sleep descent, influence, command pulse, confusion and fear animation |
| `gouging-claw`, `slashing-gust`, `gale-blast` share wind | Claw transformation/contact, slicing wind and an air burst have different silhouettes | Separate contact shapes and motion |
| `bless`, `benediction`, `guidance` share boon | Area aura and individual blessing have different extent and duration | Distinct cast beat and authoritative continuing area where applicable |

Harm also needs healing-aware presentation when restoring undead. Its initial single `void` profile expresses the damaging case. Heal already has a separate damage-family field, but that does not solve its host identity gap.

## Source evidence

- Core: `F:/dev/Pf2e.Core/Pf2e.Core/Spellcasting/Catalog/SpellCatalog.cs` and each invoked registration partial. Exploration tables are in `Spells/Expl1` through `Expl4`.
- Core metadata/rules: `Spellcasting/Catalog/Spells/Dmg2`, `Dmg3`, `Dmg4`, `Focus1`, `Focus2`, `WizFocus1`, `Domains`, `Eff1`, `Move1` and `Sus1`. `Sus1.Rank1.cs` implements Spirit Link's HP transfer.
- Ungilded: `scripts/data/PresetSpells.cs`, `PresetSpells.Ranks.cs`, `scripts/freeplay/FreeplaySpellbook.cs`, `FreeplaySpellbook.Cantrips.cs`, `FreeplayDirector.Spellbook.cs`, `scripts/presets/WayfarerCasting.cs`, `scripts/rules/ClassMagic.cs`, `ClassAction.cs` and `WayfarerFeature.cs`.
- Presentation: `scripts/fx/SpellVfxCatalog.cs` and `SpellVfxPlan.cs`.

This audit read source and counted registrations. It did not instantiate every spell, launch Godot, or change Core, runtime mappings or gameplay behavior. The root agent owns identity tests and capture verification. The subsequent Spirit Link candidate and per-spell expansion are separate from this 91-profile snapshot.

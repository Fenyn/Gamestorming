# Spell schema (batch I0)

This page lists the `SpellDefinition` fields and the seams that spell batches use. Paths are under `F:\dev\Pf2e.Core\Pf2e.Core\`. All fields are additive. A spell that leaves a field at its default resolves as it did before I0.

## SpellDefinition fields (`Spellcasting/SpellDefinition.cs`)

| Field | Type | Meaning |
| --- | --- | --- |
| `ConditionEffect` | `SpellConditionEffect` | Existing single slot. It is entry 0 of the condition list. |
| `AdditionalConditionEffects` | `List<SpellConditionEffect>` | Entries 1 and later. Each entry has its own per-degree values and durations. |
| `ConditionEffects` | `IReadOnlyList<SpellConditionEffect>` (read only) | `ConditionEffect` followed by `AdditionalConditionEffects`. |
| `FixedHeightening` | `List<SpellHeightenEntry>` | Fixed-rank heightening table ("Heightened (4th)"). See below. |
| `HeightenAreaGrowthFeet` | `int` | Feet added to the area size per `HeightenIncrement` step. |
| `Values` | `Dictionary<string, int>` | Named lane numbers (`"push-feet"`, `"status-bonus"`, `"resistance"`). Fixed entries and variants override them. |
| `CounteractRiders` | `List<SpellCounteractRider>` | Data for COUNTER-1. The spell attempts to counteract effects with `TargetTrait` (for example `"light"`) or one of `TargetSpellIds`. `Degrees` lists the target degrees that trigger it; empty means on cast. |
| `AiHint` | `SpellAiHint` (flags) | `Damage`, `Debuff`, `Buff`, `Heal`, `Zone`, `Summon`, `Utility`. |
| `Remaster` | `bool` | True for every catalog spell. |
| `RulesText` | `string` | Pack description text. `BaseAction.Description` stays the short hover. |
| `TargetComponents` | `List<ISpellTargetComponent>` | Per-target behaviour. See "Target components". |

## SpellConditionEffect fields (same file)

| Field | Type | Meaning |
| --- | --- | --- |
| `HeightenPersistentDice` | `DiceFormula` | Persistent dice added per `HeightenIncrement` step. |
| `PersistentFlatPerRank` | `int` | Flat persistent damage of this value times the cast rank (Grim Tendrils bleed). |
| `DurationKind` | `SpellConditionDuration` | How the duration counts at every degree. |
| `DurationKindOnSuccess`, `DurationKindOnFailure`, `DurationKindOnCritFailure` | `SpellConditionDuration` | Per-degree kind. `Default` falls back to `DurationKind`. |
| `SuccessConditionDurationKind` | `SpellConditionDuration` | Kind for `SuccessCondition`. |

`SpellConditionDuration` values and what the condition tracker gets:

| Kind | Number used | Tracker duration |
| --- | --- | --- |
| `Default` | rounds | The condition definition's own type (often `Encounter`). This is the old behaviour, so set a kind on every new spell. |
| `Rounds` | rounds (`DurationOn*` or `DurationInRounds`) | `SourceTurnStart`, N. "For 1 round" ends at the start of the caster's next turn. |
| `Minutes` | minutes | `SourceTurnStart`, N x 10. |
| `UntilTargetTurnEnd` | none | `TurnEnd`, 1 |
| `UntilTargetTurnStart` | none | `TurnStart`, 1 |
| `UntilCasterTurnEnd` | none | `SourceTurnEnd`, 1 |
| `Encounter` | none | `Encounter` |
| `Unlimited` | none | `Permanent` |

## SpellCostVariant fields (`Spellcasting/SpellCostVariant.cs`)

| Field | Type | Meaning |
| --- | --- | --- |
| `ConditionEffects` | `List<SpellConditionEffect>` | When not null, replaces the spell's whole condition list for this variant. |
| `ForcedMovementFeet` | `int` | Push or pull distance for this variant. MOVE-1 reads it. |
| `Projectiles` | `int` | Shards, rays or missiles. `DamageFormula` is the damage of one. |
| `ProjectilesPerHeighten` | `int` | Projectiles added per `HeightenIncrement` step (Force Barrage). |
| `SpansTwoRounds` | `bool` | The variant takes two rounds to cast. |
| `DamageTypeOverride` | `DamageType?` | Replaces `SpellDefinition.DamageType` for the main damage. The variant still needs its own `DamageFormula`, as before I0. |
| `PersistentDamageTypeOverride` | `DamageType?` | Replaces every condition entry's `ConditionDamageType`. |
| `Values` | `Dictionary<string, int>` | Overrides `SpellDefinition.Values` for this variant. |

## SpellHeightenEntry (`Spellcasting/Heightening/SpellHeightenEntry.cs`)

One entry per printed fixed rank. Fields left null or 0 keep the lower entry or the base spell value. At a cast rank the highest entry at or below that rank wins, field by field.

`Rank`, `Damage`, `Healing`, `MaxTargets`, `RangeInFeet`, `Area`, `Duration`, `DurationValue`, `ConditionEffects` (replaces the list), `Values` (merged by key), `Notes`.

## Heightening helpers (`Spellcasting/Heightening/SpellHeightening.cs`)

| Method | Returns |
| --- | --- |
| `Steps(spell, rank)` | Interval steps above the base rank. |
| `Fixed(spell, rank)` | The merged `SpellHeightenEntry` for that rank, or null. |
| `ConditionEffectsAt(spell, rank, variant)` | Condition list after variant and fixed overrides. |
| `AreaAt(spell, baseArea, rank)` | A copy of the area with fixed and interval growth. |
| `MaxTargetsAt(spell, baseTargets, rank)`, `RangeAt(spell, baseRange, rank)` | Targets and range at a rank. |
| `DurationAt(spell, rank)` | Duration kind and value at a rank. |
| `ProjectilesAt(spell, variant, rank)` | Projectile count. |
| `PersistentDiceAt(spell, effect, rank)` | Heightened persistent dice, or null. |
| `ValueAt(spell, key, rank, variant, fallback)` | A named value after variant and fixed overrides. |

`SpellDefinition.GetEffectiveDamage` and `GetEffectiveHealing` use a fixed entry's `Damage` or `Healing` as the base when one applies. Hosts and the AI use `AreaAt`, `MaxTargetsAt` and `RangeAt` to pick targets and areas. The cast also applies them: the execution reads `SpellAction.GetPlannedCastRank(caster)` before its range check and sets its range, max targets and area (with `HeightenAreaGrowthFeet`) for that rank. A host-built area that grew is recomputed and gains the new targets. `SpellCastAction.HeightenedRank` is the rank used.

## Target components (`Spellcasting/Components/`)

```csharp
public interface ISpellTargetComponent
{
    void Apply(SpellTargetContext target);
}
```

`SpellTargetContext` carries `Cast` (`SpellContext`), `Action`, `Caster`, `Target`, `Degree`, `TargetAffected`, `Rank`, `Variant`, `SpellDC`, `ConditionSource`, `AttackDegree`, and `Value(key, fallback)`.

`Degree` is the target's degree. For a spell attack it folds a failed and a critically failed attack into one result (`CriticalSuccess`). `AttackDegree` is the attack roll's degree from the caster's side, with all four results. It is null when the spell has no attack roll. A concealment miss or a cancelled attack counts as `Failure`.

The cast runs components once per target, in list order, after the degree is known and after the spell's own damage and conditions land, before healing. They run synchronously. Damage that must join the spell's damage roll uses `SpellCastAction.AdditionalDamage` or `SpellDamageComponents.Add` from a caster `ISpellCastResolutionHook`, not a target component. Components are shared by every cast of the spell, so they keep no state between calls.

The call site is `SpellAction.ApplyConditionByDegree`. It hands the spell to `SpellTargetResolution.TryResolve` when the spell uses the condition list, a variant condition or persistent-type override, fixed heightening, heightened persistent damage, a duration kind or a component. `TryResolve` applies every condition entry with the old single-slot rules (success condition, crit-fail extra condition, doubled persistent damage on a critical failure), adds the duration kind and the source rank and DC, then runs the components. Other spells keep the old path.

Other call sites: `SpellAction.ApplyDamageToTarget` applies `DamageTypeOverride` when the damage type passed in is the spell's own. `SpellCastAction.CopyVariant` copies the new variant fields. `SpellCastAction.PrepareAndCast` calls `ReactionManager.CheckSpellCastReactions` after the cast rank is set, and a reaction that returns false disrupts the cast.

## Not in I0

- Cube areas. Added later as `AreaType.Cube` and `AreaCalculator.GetCubeTiles` (Spout).

## Catalog spells in SpellDatabase (`Data/SpellDatabase.cs`)

`SpellDatabase.GetById` checks the registered `Spells` list first, then `SpellCatalog` by id or alias. A catalog spell is created once per database and cached, so every caller gets the same instance. Bestiary creatures resolve their stat-block spells this way, with no whitelist. `GetByTraditionAndRank` also returns catalog spells, except where `Spells` already holds that id, an alias of it, or a spell of the same name at that rank. `SpellDatabase.Catalog()` lists the cached catalog instances.

Old host ids (`preset-*`, `freeplay-*`) become aliases through the third argument of `registrar.Register`. While a host preset with that id is still in `Spells`, the preset wins.

## Worked example

A batch file under `Spellcasting/Catalog/Spells/<Batch>/` registers its spells from its partial and adds a component in its lane folder.

```csharp
// Spellcasting/Catalog/Spells/Dmg2/Dmg2.Rules.cs
public static partial class SpellCatalog
{
    static partial void RegisterDamageSpells(SpellRegistrar registrar)
    {
        registrar.Register("enfeeble", Enfeeble, "preset-enfeeble");
    }

    private static SpellCastAction Enfeeble()
    {
        var enfeebled = ConditionDatabase.Instance?.Enfeebled;
        return new SpellCastAction
        {
            SpellId = "enfeeble", ActionName = "Enfeeble", ActionCostCount = 2,
            Spell = new SpellDefinition
            {
                SpellLevel = 1, Remaster = true, AiHint = SpellAiHint.Debuff,
                Traditions = { SpellcastingTradition.Arcane, SpellcastingTradition.Divine, SpellcastingTradition.Occult },
                DefenseType = SpellDefenseType.Save, SaveType = SavingThrow.Fortitude,
                ConditionEffect = new SpellConditionEffect
                {
                    Condition = enfeebled, ValueOnSuccess = 1, ValueOnFailure = 2, ValueOnCritFailure = 3,
                    DurationOnSuccess = 1, DurationOnFailure = 1, DurationOnCritFailure = 1,
                    DurationKindOnSuccess = SpellConditionDuration.Rounds,
                    DurationKindOnFailure = SpellConditionDuration.Minutes,
                    DurationKindOnCritFailure = SpellConditionDuration.Minutes,
                },
                FixedHeightening = { new SpellHeightenEntry { Rank = 3, MaxTargets = 5 } },
                TargetComponents = { new LogDegreeComponent() },
            },
        };
    }
}

// Spellcasting/Catalog/Spells/Dmg2/LogDegreeComponent.cs
internal sealed class LogDegreeComponent : ISpellTargetComponent
{
    public void Apply(SpellTargetContext target)
    {
        if (!target.TargetAffected) return;
        CombatLog.Emit($"{target.Target.Name}: {target.Degree} at rank {target.Rank}", CombatLogSeverity.Info, isDetail: true);
    }
}
```

The host picks up to `SpellHeightening.MaxTargetsAt(spell.Spell, 1, rank)` targets. Each target gets enfeebled by its degree, then the component runs.

## Effects (I2)

The effect engine lives in `Spellcasting/Effects/` (namespace `PF2e.Spellcasting.Effects`). A spell effect is a set of grants with a duration. It sits on one creature and ends by its duration, by Dismiss, when its source spell ends, at daily preparations, or when a rule calls `End`.

### Types

| Type | Meaning |
| --- | --- |
| `SpellEffectDefinition` | `Id`, `Name`, `Duration`, `DurationValue`, `Dismissable`, `Harmful`, `EndsAfterRoll`, `Grants`. Shared by every cast, so build one per rank when numbers heighten. `WithValues(int[])` copies it with new grant values. |
| `SpellEffectInstance` | One live effect: `Owner`, `Caster`, `SourceSpell`, `SourceSpellId`, `Rank`, `CastId` (shared by every target of one cast), `RemainingRounds`, `Values` (resolved grant values), `IsActive`, `End()`. |
| `SpellEffectRequest` | Input to `SpellEffects.Apply`: definition, owner, caster, source spell, rank, `CastKey` (any object shared by the cast's targets), `SustainSource`. |
| `SpellEffectTracker` | Per creature, from `SpellEffects.Of(c)`. Holds `Active` and `CastByOwner`. It lives outside encounter state, so long effects carry over between encounters. |
| `SpellEffectCatalog` | Definition factories by id, `Register(id, rank => definition)`. A snapshot can rebuild only registered ids. |
| `SpellEffectSummary` | Numbers for the AI planner and hovers. See "AI summary". |
| `ApplySpellEffect` | `ISpellTargetComponent` that applies an effect to each target. A spell with no target applies it to the caster. |
| `DismissSpellEffectAction` | `Actions/DismissSpellEffectAction.cs`. Dismiss, 1 action, concentrate. |

### Durations (`SpellEffectDuration`)

| Kind | Ends |
| --- | --- |
| `Rounds` | After N starts of the caster's turn. "For 1 round" ends at the start of the caster's next turn. |
| `Minutes`, `Hours` | Like `Rounds`, with N x 10 and N x 600 rounds. |
| `UntilCasterTurnStart` | At the start of the caster's next turn. |
| `UntilCasterTurnEnd` | At the first end of the caster's turn. When cast on the caster's turn, that is the same turn. |
| `UntilCasterNextTurnEnd` | At the end of the caster's next turn. |
| `UntilTargetTurnStart`, `UntilTargetTurnEnd` | At the start or the first end of the owner's turn. |
| `Encounter` | When the encounter ends. |
| `Sustained` | When the sustain entry ends. `DurationValue` caps it in rounds when above 0. |
| `UntilDailyPreparations` | At the caster's or the owner's next daily preparations. |
| `Unlimited` | Only by Dismiss, the source spell ending, or `End`. |

A restored effect has no caster object, so its caster-relative durations count on the owner's turns.

At encounter end, effects of 1 minute or less, sustained effects and turn- and encounter-bound effects end. Effects longer than 1 minute, `UntilDailyPreparations` and `Unlimited` carry over. `SpellEffects.AdvanceMinutes(c, n)` takes exploration time off counted effects.

`DailyPreparationRules.Prepare` calls `SpellEffects.OnDailyPreparations`. Every effect on the creature ends except `Unlimited` ones, and so does every `UntilDailyPreparations` effect it cast on others.

### Grants

| Grant | Effect while active |
| --- | --- |
| `ModifierGrant(stat, type, value, appliesWhen)` | Typed bonus or penalty in the owner's `ModifierStack`. The stack applies PF2e stacking: the highest bonus and the worst penalty of each type count, and untyped values add. `appliesWhen(effect, context)` filters by context, such as "against creatures other than the caster". |
| `TemporaryHitPointsGrant(n)` | `Health.GrantTempHP`. The owner keeps the higher amount. Ending the effect clears the temporary HP only while they are still this effect's. |
| `ResistanceGrant`, `WeaknessGrant`, `DamageImmunityGrant` | Entries in `DefenseProfile`, keyed by the instance. |
| `SpeedGrant(mode, feet)`, `SpeedGrant.EqualToSpeed(mode)` | `MovementSpeedGrants` (movement agent). The mode's Speed becomes at least the value. Ending a fly grant calls `FlightRules.CheckFlightLost`. A land Speed change is a `ModifierGrant` on `StatType.Speed`. |
| `SenseGrant.LowLightVision()`, `.Darkvision()`, `.Tremorsense(ft)`, `.Scent(ft)`, `.Other(...)` | Vision raises a PC's `Stats.Vision` and puts it back at the end, as `VisionFeature` does. Every sense is listed by `SpellEffects.GrantedVision` and `SpellEffects.GrantedSenses`. |
| `FortuneGrant(rolls, misfortune, consumeOnUse)` | Skill and Perception checks read it through their rule events. Strikes (`AttackResolver`), spell attacks (`SpellAttackRolls`) and spell saves (`SpellAction.ResolveSave`) read it through `SpellEffectFortune.RollD20`. Other save resolvers do not yet. With `consumeOnUse`, the effect ends after the next roll of a listed kind. |
| `ImmunityWindowGrant(key, perCaster)` | Changes no rule. Spells check `SpellEffects.IsTemporarilyImmune(target, key, caster)` before they affect a target. |
| `CallbackGrant(label, onApply, onRemove)` | Lane code (battle forms, auras, strike riders) that starts and ends with the effect. |

`SpellEffectDefinition.EndsAfterRoll` ends the effect after the owner's next roll of that kind ("your next attack roll"). The engine ends it on the roll's `DegreeAdjustmentContext` (or `InitiativeContext`), after the roll has used the bonus.

### Calls

| Call | Does |
| --- | --- |
| `SpellEffects.Apply(request)`, `Apply(definition, owner, caster, rank, spellId)` | Starts an effect. A definition the owner already has is replaced, so the same spell never stacks with itself. |
| `SpellEffects.End(effect)`, `EndCast(effect)` | Ends one effect, or every effect of its cast. |
| `SpellEffects.EndSpell(caster, spellId)`, `EndSpell(caster, spellAction)` | Ends every effect the caster made with that spell (for counteract). |
| `SpellEffects.Dismiss(caster, effect)`, `Dismissable(caster)` | Dismiss ends the whole cast and removes a sustained source from the sustain list. `Dismissable` lists one effect per cast. |
| `SpellEffects.On(c)`, `Has(c, id)` | Effects on a creature. |
| `SpellEffects.BindEncounter(turns)` | Counts durations on that turn manager for combatants that already have effects. Effects applied during an encounter bind themselves. |
| `SpellEffects.Capture(c)`, `Restore(c, list)` | Used by `CharacterLiveState` (`SpellEffects` field). |
| `SpellEffects.OnEffectApplied`, `OnEffectEnded` | Static events for the host. |

An effect from a sustained spell ends when the caster's `SustainedSpellTracker` entry ends. `ApplySpellEffect` passes the entry from `SpellTargetContext.ConditionSource`.

### AI summary

`definition.Summarize()` or `instance.Summarize()` returns a `SpellEffectSummary`. It has `Modifiers` (stat, type, value, conditional), `TemporaryHitPoints`, `Resistances`, `Weaknesses`, `DamageImmunities`, `Speeds`, `Vision`, `Senses`, `FortuneOn`, `MisfortuneOn`, `ImmunityWindows`, `Other`, `Harmful` and the duration.

`SpellEffectSummary.Gain(target, definition, stat)` is the change to the target's total for that stat after stacking. A +1 status bonus to attack rolls gains 0 on a creature that already has one. Umbrella stats count, so a bonus to `AttackRoll` shows on `MeleeAttack`.

### Worked example

A spell that gives one ally a +1 status bonus to attack rolls for 1 minute, and the caster can Dismiss it.

```csharp
private static readonly SpellEffectDefinition Inspired = CreateInspired();

private static SpellEffectDefinition CreateInspired()
{
    var definition = new SpellEffectDefinition
    {
        Id = "inspire", Name = "Inspired", Duration = SpellEffectDuration.Minutes, DurationValue = 1, Dismissable = true,
    };
    definition.Grants.Add(new ModifierGrant(StatType.AttackRoll, ModifierType.Status, 1));
    SpellEffectCatalog.Register(definition);
    return definition;
}

private static SpellCastAction Inspire() => new()
{
    SpellId = "inspire", ActionName = "Inspire", ActionCostCount = 2, RequiresTarget = true, TargetMode = TargetMode.Allies,
    Spell = new SpellDefinition
    {
        SpellLevel = 1, Remaster = true, AiHint = SpellAiHint.Buff, DefenseType = SpellDefenseType.None,
        Duration = SpellDuration.Minutes, DurationValue = 1,
        Traditions = { SpellcastingTradition.Divine },
        TargetComponents = { new ApplySpellEffect(Inspired) },
    },
};
```

The cast applies the effect to the ally with the caster as source and 10 rounds left. A second cast replaces it. `new DismissSpellEffectAction().Execute(caster, ally)` spends 1 action and ends it. `SpellEffectCastTests` runs this example.

## Zones (I3)

A zone is a spell area that stays on the board. The code is in `Spellcasting/Zones/` (namespace `PF2e.Spellcasting.Zones`). The tests are in `Pf2e.Core.Tests/Rules/Spells/Zones/`.

### Types

| Type | Meaning |
| --- | --- |
| `SpellZoneDefinition` | The rules of one kind of zone, shared by every zone made from it. `Key`, `Name`, `Shape` and `SizeFeet` (override the spell area), `FollowsCaster`, `Terrain` (`Difficult` adds 1 square of cost, `GreaterDifficult` adds 2), `BlocksMovement`, `ConcealmentDC` (5 or 11), `BalanceAgainstSpellDC` or `BalanceDC`, `HazardDamage` and `HazardDamageType`, `Light`, `Affects`, `Triggers`, `SustainMoveFeet`, `SustainGrowFeet`, `MaxSizeFeet`, `Disposition` and `AiNote` (AI overrides). |
| `SpellZoneTrigger` | `Timing` (`Created`, `Enter`, `TurnStart`, `TurnEnd`), `Save`, `BasicSave`, `Damage`, `DamageType`, `HeightenDamage` (dice per heightening step), `Conditions`, `Effect` (an `ISpellZoneTriggerEffect` for lane behaviour), `IgnoreStep`, `OncePerRound`, `Label`. A trigger with no save counts as a failure. A save that is not basic applies damage on a failure or worse. |
| `SpellZoneCondition` | `Condition`, `Value`, `AtOrWorse` (the best degree that still applies it), `WhileInZone` (the condition ends when the creature leaves or the zone ends). Other conditions take the sustain entry as their source, so they end with a sustained spell. |
| `SpellZoneAffects` | Whom triggers and helpful effects reach: `Everyone`, `CasterAllies` (caster included), `CasterEnemies`. Terrain, concealment and light reach everyone. |
| `SpellZonePlacement` | `Shape`, `Origin`, `SizeFeet`, `WidthFeet`, `Anchor` or `AnchorTile`, `ExcludeAnchor`, `Tiles`. Shapes are `Burst`, `Emanation`, `Cone`, `Line`, `Cube` (a square with its north-west corner at `Origin`; 10 ft is 4 squares) and `Tiles`. Burst, emanation, cone and line use `AreaCalculator`, so a zone covers the squares the spell area covered. |
| `SpellZone` | One live zone: `Definition`, `Caster`, `Placement`, `Tiles`, `SpellAction`, `SpellId`, `Rank`, `DC`, `RemainingRounds`, `SustainEntry`, `SustainMoveFeetAvailable`, `AiInfo`, `Contains(tile)`, `Covers(creature)`, `Affects(creature)`. |
| `SpellZoneAiInfo` | `Disposition` (`Harmful`, `Helpful`, `Mixed`, `Neutral`), `Affects`, `HindersMovement`, `Damages`, `Conceals`, `Summary` (for example "harmful to enemies of Ezren: difficult terrain, Reflex or fall prone"), `Reaches(c)`, `IsHarmfulTo(c)`, `IsHelpfulTo(c)`. Terrain makes a zone harmful to everyone. Damage or conditions make it harmful to `Affects`. Concealment alone makes it `Mixed`. Zones that help need `Disposition` set. |

### Registry

`SpellZoneRegistry.For(runtime)`, `SpellZoneRegistry.Current` and `TileEffectRules.Zones` return the encounter's registry. `SpellZoneRegistry.Install(runtime)` wires it and returns a handle:

- The four `TileEffectRules` providers return the higher of the provider found there and the zones. Disposal puts back each provider that is still the registry's.
- `TurnManager.OnTurnStart` counts down the caster's timed zones and fires `TurnStart` triggers. A zone ends at the start of the caster's turn when its rounds reach 0. `OnTurnEnd` fires `TurnEnd` triggers and the hazard. `OnEncounterEnd` ends every zone that does not outlast the encounter. With a map key (`SpellDurations.OnEncounterStart(turns, runtime, mapKey)`), a zone that outlasts it is carried instead (see "Durations").
- `BattleGrid.OnCreatureMoved` (the grid passed to `Install`, else `runtime.MovementPolicy.Grid`) fires `Enter` triggers on a creature that arrives in a zone it was not in. The engine never raises `EncounterMovement.OnMovementStep`, so the registry uses the grid event, which forced movement also raises. A move whose `BeforeMoveEventArgs.IsStride` is false counts as a Step for `IgnoreStep`; a forced move does not. A zone with `FollowsCaster` moves with its caster.
- `EncounterEvents.SpellResolved` makes a zone for each `SpellZoneComponent` in the resolved spell's `TargetComponents`, also when the area held no creature.

Methods: `Create(definition, placement, caster, cast)`, `CreateFromCast(ctx, definition)`, `Move`, `Resize`, `Sustained(zone)` (grows by `SustainGrowFeet` up to `MaxSizeFeet` and grants `SustainMoveFeet`), `TrySustainMove(zone, origin)` (spends the granted feet), `Dismiss` (also removes the sustain entry), `EndSpell(spellAction)`, `End`, `EndAll`, `ZonesAt(tile)`, `ZonesOf(caster)`, `Snapshot()`, `Restore(snapshot, definitions, characters)`. Tile queries: `ExtraMovementCostAt`, `IsBlocked`, `ConcealmentDCAt`, `BalanceDCAt`, `LightAt`. `Changed` and `Version` report every change.

`OnTurnStartAsync`, `OnTurnEndAsync`, `OnCreatureMovedAsync` and `ResolveCreatedAsync` are public. The event handlers run them through `ReactionSuspension.Run`, so `FinishTurnAsync` waits for their saves.

Duration from the cast: `Rounds` and `Minutes` become rounds (1 minute is 10). `Hours` become 600 rounds per hour. A sustained spell's zone ends when its `SustainedSpellEntry` leaves the caster's tracker (not sustained, dismissed, maximum duration, encounter end).

Carry-over: a zone that is not sustained and lasts longer than 1 minute outlasts the encounter (`SpellZone.OutlastsEncounter`). A zone placed on the map waits under the encounter's map key. It comes back only in a later encounter with the same key, and it ends when the party leaves that map (`SpellDurations.LeaveMap`). A zone attached to a creature (`Placement.Anchor` set) travels with that creature and comes back in the next encounter that has it, on any map. Exploration time (`SpellDurations.AdvanceTime`) counts down every carried zone. With no runtime or no map key, every zone ends with the encounter.

A zone spell that moves or grows when sustained sets `SpellDefinition.SustainEffect = new SpellZoneSustainEffect()`. The host then calls `TrySustainMove` with the square the player picks.

### Grid and pathfinding

The pathfinder reads `TileData.EffectiveMovementCost`, not `TileEffectRules`. `SpellZoneGridSync(grid, registry)` copies zone movement cost and Balance DC into `TileData.DynamicMovementCostExtra` and `DynamicBalanceDC`. It restores each tile's earlier value when the last zone leaves it. It does not set `DynamicBlocked`, because that field also blocks sight and line of effect. Code that adds `TileEffectRules.GetExtraMovementCost` to `EffectiveMovementCost` would count a zone twice.

### Light (wiring for the lighting provider)

`ISpellZoneLightSource.LightAt(tile)` returns `ZoneLightAt`: `Level` (the brightest zone light, or null), `LightRank`, and `DarknessRank` (the highest magical darkness, or 0). `SpellZoneRegistry.Find(spatial)` returns the source, or null when the encounter has no zones. `EncounterLighting` needs this call:

```csharp
var zone = SpellZoneRegistry.Find(_spatial)?.LightAt(tile) ?? ZoneLightAt.None;
```

In `DarknessRankAt`, take `Math.Max(rank, zone.DarknessRank)`. In `LevelAt`, after the source loop, use `zone.Level` when it is brighter than the level so far and either no darkness covers the tile or `zone.LightRank` is higher than the darkness rank. Until that call exists, zone light has no effect on combat.

### Host

`scripts/combat/SpellZoneBridge.cs` installs the registry and the grid sync. `EngineEncounterScope` calls `SpellZoneBridge.Attach(Runtime, grid)` after the grid wires its providers. The runtime's cancellation releases the bridge before the scope clears the providers. `scripts/combat/SpellZoneMesh3D.cs` and `scenes/combat/spell_zone_mesh.tscn` tint each zone square by `AiInfo.Disposition` and draw an edge strip where the zone ends. The scene is not in `combat.tscn` yet. `CombatScene` must instance it and call `SetHeightMap` with the board's height map.

### Worked example: Grease, area form

Grease covers 4 contiguous squares for 1 minute. Creatures in the area when it is cast save or fall prone. A creature that moves onto it with an action other than Step or Crawl must Balance against the spell DC.

```csharp
private static SpellCastAction GreaseArea()
{
    var zone = new SpellZoneDefinition
    {
        Key = "grease", Name = "Grease",
        Shape = SpellZoneShapeKind.Cube, SizeFeet = 10,
        BalanceAgainstSpellDC = true,
        Triggers =
        {
            new SpellZoneTrigger
            {
                Timing = SpellZoneTiming.Created, Save = SavingThrow.Reflex, Label = "Reflex or fall prone",
                Conditions = { new SpellZoneCondition { Condition = Condition.Prone } },
            },
        },
    };
    var spell = new SpellDefinition
    {
        SpellLevel = 1, Remaster = true, AiHint = SpellAiHint.Zone,
        Traditions = { SpellcastingTradition.Arcane, SpellcastingTradition.Primal },
        DefenseType = SpellDefenseType.None,
        Duration = SpellDuration.Minutes, DurationValue = 1,
    };
    spell.TargetComponents.Add(new SpellZoneComponent(zone));
    return new SpellCastAction { SpellId = "grease", ActionName = "Grease", ActionCostCount = 2, Spell = spell };
}
```

The host aims the cast at a square, so `AreaResult.Origin` is the cube's corner. When the cast resolves, the registry makes the zone with the caster's spell DC and 10 rounds. It rolls a Reflex save for each creature in the 4 squares and knocks prone those that fail. `TileEffectRules.GetBalanceDC` and `TileData.BalanceDC` return the spell DC on those squares. At the start of the caster's turn 10 rounds later the zone ends and the grid tiles go back. `SpellZoneTests.ResolvedCastWithAZoneComponentMakesTheZone` runs the cast path.

Update 2026-10-26: the catalog Grease differs from this example. Its area is a cost variant of 4 chosen contiguous squares (`AreaType.Squares`, `Utilities/ContiguousSquares.cs`), each within range and line of effect, and a trigger's `AlternativeSkill` lets a creature roll Acrobatics when that is higher. The "Object" cost variant targets one item of Bulk 1 or less on or under a creature (`Zone1/GreaseObject.cs`, `IItemTargetSpell`): a held weapon (failure -2 circumstance to attacks with it, critical failure drops it), worn armor (+2 circumstance to Fortitude DC against Grapple), or a dropped item lying in the creature's space (picking it up takes Reflex or Acrobatics). The object form leaves no zone.

Update 2026-10-26 (later): the object form now follows the pack text more closely.
- Any held item of Bulk 1 or less can be greased, a held shield included.
- A failure gives a -2 circumstance penalty to every check that uses the item: attack rolls with it, and the skill check of a maneuver made with it (Trip, Disarm, Shove, Grapple, Reposition through `SkillActionBase.PerformingWeapon`).
- Each greased item has its own effect, `grease-grip:<item id>`, so two greased items on one holder keep two penalties. A snapshot rebuild finds the item by its id among the owner's belongings.
- On a critical failure a weapon lands in an adjacent open square (`EncounterWeapons.Release`), as the pack text says ("The object lands in an adjacent square of the GM's choice"). With no board it falls in the holder's space. A shield goes to the holder's dropped items. A buckler is strapped on and stays.
- Worn armor: the wearer rolls nothing. The pack text gives the check and its results to a "holder or wielder" and gives a worn object only the +2 against Grapple.
- Skip on the item prompt cancels the cast before anything is spent (`RogueChoiceEvents.RequestItemOrCancel`). Strike-1 and Expl-2 item spells do the same. The host stages the item before the cast shows (`SpellCastChoices.ChooseItem`).

Update 2026-10-26 (board items):
- Every released held item lies on a board square. `EncounterWeapons.ReleasedWeapon.Item` is the item (a weapon, a shield or another held object); `Weapon` is that item as a weapon, null otherwise. `EncounterWeapons.Release(owner, ItemInstance, square)` drops a held shield out of its owner's equipment (`EquipmentHolder.DropShield`) or frees the hand that holds another item. A Grease critical failure puts any of them in an adjacent square. With no board a weapon falls in the holder's space and a shield goes to the dropped items, as before.
- `RecoverReleasedWeaponAction` ("Pick Up Ground Item", 1 Interact) picks up any item in the actor's space. It keeps the weapon prompt when only weapons are on offer and uses the item prompt otherwise. `EncounterWeapons.CanTake` refuses a shield to a creature that owns another shield or has no free off hand. A greased item takes the Reflex or Acrobatics check first (`GreaseObject.TryLift`). At the encounter end a shield goes back to its owner and another item is carried.
- The host draws each ground item as its equipment icon on its square (`GroundItems3D`, `scenes/combat/ground_items.tscn`).
- The greased mark is in `ItemStateSnapshot` (`GreaseRounds`, `GreaseDC`). `RestoreState` puts it back in the current encounter. A snapshot with no mark leaves a live mark alone.
- `SkillCheckContext.Item` names the item a check uses: the maneuver weapon, or the tool of a skill action (`SkillActionBase.ToolItemId`, `Utilities/ToolItems.cs`, matched by pack id, held first, then carried). Administer First Aid, Advanced First Aid, Battle Medicine and Treat Condition use a healer's toolkit. The Grease grip penalty applies to any check whose item is the greased one.

Gaps: the movement code decides whether a mover rolls Balance on a tile with a Balance DC. A ground item's square is not in a snapshot. Ungilded keeps healer's toolkits as a marker list (`HealersToolkit`), not as items, so in game no toolkit can be greased yet. Core has no Disable a Device or Pick a Lock action, so the thieves' toolkit id has no user.

### Line of effect for areas

`Utilities/AreaLineOfEffect.cs`. A burst's centre, a cube's corner and each chosen square must be outside a wall and in line of effect from the space range is measured from (`CanPlaceAt`). `SpellCastAction` refuses a cast whose placed origin fails that check, before any cost, and drops area squares and targets the origin has no line of effect to (an emanation, cone or line starts from the caster's space). `AreaCalculator.GetAreaTiles` and `SpellZoneFootprint.Tiles` apply the same filter, so zones stop at walls. The AI placement code (`AIAreaTargeting`, `SpellZoneValue.SquareSets`) skips origins the caster cannot place. Walls (`SpellWallCastAction`) keep their own placement rules.

### Line of effect for targets

`Utilities/SpellLineOfEffect.cs` (Player Core p. 426: you need line of effect to a target). A spell that picks creatures (`SpellAction.IsCreatureTargeted`: an active variant that is not an area, or a spell with no area) needs line of effect from its origin, the caster or a bound Spell Relay, to each target. `SpellAction.CanPerform` refuses a target without it, and `SpellCastAction` refuses a multi-target cast before any cost when any target lacks it. The host lights only targets in line of effect (`SpellActions.Reachable`). The AI drops a plan whose target it cannot reach from where it would cast, and drops extra targets it cannot reach. Strikes and maneuvers already checked line of effect (`StrikeAction`, `TripAction`, `DemoralizeAction`). Adjacent squares always have line of effect in `GridSpatialRules`, so a wall stops reach only when a square lies between.

### Helpful areas in the AI

`AI/Planning/SpellPlanNode.HelpfulAreas.cs`, `AIAreaTargeting.FindBestHelpfulPlacement`. An aimed area that targets allies, or heals, and an area buff are placed on the allies. Each covered creature adds its value: healing up to the HP it is missing, a buff's `SpellEffectValue.BuffValue`. An enemy subtracts its value unless the spell affects only allies.

Update 2026-10-26: `SpellPlanNode.AimedArea` names the area an aimed cast places: the base action's (`RequiresAreaTarget`), or a cost variant's when that variant is an area with a range (Pillar of Water style) or a self-centred cone or line. The harmful planner (`PlanAimedAreaCast`) and the helpful planner both use it and put the variant on the node. A self-centred cone or line is valued as a cone pointed at the best group (`AIAreaTargeting.FindBestDirectional`, or the allies' squares for a helpful one), not as an emanation of its length. `AITurnExecutor.ExecuteSpell` places any variant `AimedArea` returns at `AreaOrigin`; a self-centred burst or emanation still resolves around the caster in `SpellCastAction.BuildSelfCenteredResult`.

Update 2026-10-26: range applies to every target of a creature-targeted cast. `SpellAction.TargetNeedsRange` is true for a variant that is not an area whatever the base spell's area, and for a base cast with no area. `CanPerform` checks the first target, `SpellCastAction` refuses a cast with any target out of range before any cost, and the Spell Relay offer looks at every target.

Update 2026-10-26: the host aims a self-centred cone or line variant (Elemental Annihilation Wave) like any cone (`SpellActions.KindOf` gives `AreaAim`). It used to cast it as a self area, and `BuildSelfCenteredResult` then always pointed it east.

## Durations

This section covers how lasting spell systems carry over between encounters, through travel and rest, and through snapshots. The facade is `Spellcasting/Effects/SpellDurations.cs`. It replaces the end-of-encounter rule in "Zones (I3) > Registry" when the host gives a map key.

### Host calls

| Call | When | Does |
| --- | --- | --- |
| `SpellDurations.OnEncounterStart(turns, runtime, mapKey)` | After the turn order exists (it replaces `SpellEffects.BindEncounter`). | Relinks restored effects to their casters, binds effects and lasting spells to `turns`, prepares sustain trackers, and moves carried zones, auras and walls into the encounter's registries. A `mapKey` different from the last one first ends what was carried on the old map. |
| `SpellDurations.OnEncounterEnd(runtime)` | Only when the runtime is torn down without `TurnManager.EndEncounter`. | Carries the outlasting zones and walls. The systems handle `TurnManager.OnEncounterEnd` themselves. |
| `SpellDurations.AdvanceTime(party, elapsed)` | Travel, rest, any exploration time (next to `ExplorationSpells.AdvanceTime`). | Takes whole minutes off counted effects, the party's lasting spells and every carried zone. |
| `SpellDurations.LeaveMap(mapKey)` | The party leaves a map node. | Ends the zones, auras and walls carried on that map and the lasting spells behind them. |
| `SpellDurations.OnDailyPreparations(actor)` | Only without `DailyPreparationRules.Prepare`, which already calls `SpellEffects.OnDailyPreparations`. | Ends effects as before, and also the actor's lasting spells and carried zones, except unlimited ones. |

With no runtime or no map key, zones, auras and walls end with the encounter as before. Effects and lasting spells carry over by duration either way.

### The rule

A spell carries over when it is not sustained and lasts longer than 1 minute: more than 10 rounds, hours, until daily preparations, or unlimited. Everything else ends at encounter end. Sustained spells end because no one sustains them between encounters.

| System | Carries over | Notes |
| --- | --- | --- |
| I2 effects | `SpellEffects.OutlastsEncounter` | Unchanged. |
| Lasting spells (`ActiveSpell`) | `ActiveSpell.OutlastsEncounter` | The spell counts its own `RemainingRounds` on the caster's turns and rebinds with `ActiveSpell.BindEncounter`. A kept-alive spell with no Core duration (Bind Undead's 1 day) counts as until daily preparations. `ActiveSpellBehavior.OutlastsEncounter` overrides the rule. |
| Zones | `SpellZone.OutlastsEncounter` | A zone of a lasting spell follows that spell. Other zones read `DurationKind` and `DurationRounds` from the cast. A zone made directly with no duration does not carry over. |
| Auras | the aura's lasting spell | The aura zone is detached and adopted as the same `SpellAura` object, so its spell, grants and remembered saves stay. Its effects on creatures end between encounters and come back on `Reattach`. |
| Walls | the wall's lasting spell | Map-bound. The wall's terrain zone is carried as a zone. |

`SpellZoneRegistry.DurationRounds` now returns 600 rounds per hour, so hour-long zones count down.

### Map-bound and travelling

Zones and walls are map-bound: a zone or wall placed on the map carries over only to an encounter with the same map key, and it ends when the party leaves the node. A zone attached to a creature (`Placement.Anchor` set, such as an emanation that follows the caster) travels: the next encounter that has the creature takes it back, on any map. `SpellMapCarryover` holds what waits between encounters. Its `Zones(mapKey)` and `Walls(mapKey)` list it.

`ISpellZoneHook` has two new default methods. `Detached(zone)` runs when a zone leaves its registry to carry over, and `Adopted(zone)` runs when a later registry takes it with a new `Id`.

### Dismiss

`DismissActiveSpellAction` (`dismiss-spell`, 1 action, concentrate) ends a lasting spell and every effect it put on creatures. `SustainRules.Refresh` offers it while the caster has a dismissable spell. A spell is dismissable when its rules text names the Dismiss action or `ActiveSpellBehavior.CanDismiss` returns true. Aura spells answer false because they grant their own Dismiss.

### Snapshots

| Data | Saved by | Rebuilt by |
| --- | --- | --- |
| Effects | `CharacterLiveState.SpellEffects` | `SpellEffectCatalog`. A snapshot now saves `Duration` and a lane `Variant` tag. `RegisterRebuild(id, rebuild => ...)` reads the owner, duration and tag. `RegisterPrefix` rebuilds ids that name an item. |
| Weapon-bound effects | same | `WeaponBoundEffects` (`StrikeMods/`) finds the weapon by `InstanceId` on the owner. Runic Weapon, Conductive Weapon and Ghostly Weapon are registered. Blazing Armory makes its weapon again with the saved id. |
| Compulsions | `CharacterLiveState.Compulsions` (progress only), `CompulsionSnapshots.Capture(c, includeShort: true)` for an encounter snapshot | `CompulsionSnapshots.Restore`. Charm comes back with its critical result. Croak Voice is not rebuilt. |
| Lasting spells | `CharacterLiveState.LastingSpells` | `LastingSpellSnapshots.Restore`. A spell comes back only when `ActiveSpellBehavior.Restore(spell)` rebuilds its world state. The default returns false, so Marvelous Mount and Bind Undead need an override in their behaviours. |
| Auras | `SpellAuraSnapshots.Snapshot` | `SpellAuraSnapshots.Restore` gives each aura a spell from `ActiveSpell.Restore`, so a restored aura can grow and be dismissed. |
| Zones | `SpellZoneRegistry.Snapshot` | `Restore`. Entries now save `DurationKind` and `DurationRounds`. |

`CharacterLiveState.Restore(character, dailySpellFactory, characters)` resolves caster and target ids. Without the resolver, restored effects get their casters back at the next `OnEncounterStart` through `SpellEffects.RelinkCasters`.

Gaps: the map carry-over is held in memory and is not part of any save. Walls and created objects have no snapshot. Created objects (`SpellObject`) are not carried.

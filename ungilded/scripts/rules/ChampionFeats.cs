using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using PF2e.Spellcasting.Counteract;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Presets;

namespace Ungilded.Rules;

/// <summary>The champion's low-level class feats.</summary>
internal static class ChampionFeats
{
    internal static readonly IReadOnlyList<FeatActionSpec> Actions =
    [
        new("defensive-advance", "Defensive Advance", 2, "Raise your shield and Stride. Then you can make a melee Strike against a foe in your reach.")
        {
            Traits = [TraitIds.Flourish],
            Allowed = (actor, _) => ChampionActions.CanShield(actor) && Moves(actor).Count > 0,
            Choose = async (action, runtime, actor, _) =>
                await runtime.Choices.RequestDestination(actor, actor, Moves(actor)) is { } square ? owner => Advance(owner, actor, square, action) : null,
            // The hero's own turn already moves, raises the shield and Strikes.
            Autobattle = _ => false,
        },
        new("desperate-prayer", "Desperate Prayer", 0, "At the start of your turn, with no Focus Points, gain 1 Focus Point. It is lost at the end of the turn. Once per day.")
        {
            UsesPerDay = 1,
            Allowed = (actor, _) => !actor.Combat.HasActedThisTurn && actor.Spellcasting is { MaxFocusPoints: > 0, HasFocusPoints: false },
            Choose = (_, _, actor, _) => FeatActions.Ready(() => FeatEncounter.State(actor).Prayed = actor.Spellcasting.RestoreFocusPoint()),
        },
    ];

    private static List<PF2e.Vector2Int> Moves(ICharacter actor) => Movement(actor) is { } movement && MoveLegality.StrideBlockedReason(actor) == null
        ? movement.GetReachableTiles(actor).OrderBy(tile => AreaCalculator.GetPF2eDistance(actor.GridPosition, tile)).ToList() : [];

    private static MovementActions? Movement(ICharacter actor) => EncounterRuntime.Of(actor) is { } runtime ? MovementActions.Of(runtime) : null;

    private static async Task<ActionExecutionResult> Advance(EncounterRuntime runtime, ICharacter actor, PF2e.Vector2Int square, BaseAction action)
    {
        if (!actor.Equipment.IsShieldRaised) actor.Equipment.RaiseShield(actor);
        var moved = await MovementActions.Of(runtime)!.ExecuteReadiedStride(actor, square, new StrideAction { ActionCostCount = 0, IsFreeAction = true });
        if (moved != ActionExecutionResult.Completed || !FlankingRules.CanAttack(actor)) return moved;
        int reach = FeatActions.MeleeReach(actor);
        var foes = CombatantQuery.ScanCombatants(runtime.World.Registry, actor, enemies: true, foe => foe.Health.IsAlive && ReachRules.IsWithinReach(actor, foe, reach)).ToList();
        if (foes.Count == 0) return moved;
        var foe = foes.Count == 1 ? foes[0] : await runtime.Choices.RequestTarget(actor, foes);
        return foe == null ? moved : await StrikeExecution.ResolveAsync(done => StrikeResolver.ExecuteStrike(actor, foe, action, onComplete: done));
    }

    /// <summary>The conditions each mercy lets a two-action Lay on Hands counteract.</summary>
    private static readonly IReadOnlyDictionary<string, Condition[]> Mercies = new Dictionary<string, Condition[]>
    {
        ["mercy-body"] = [Condition.Blinded, Condition.Dazzled, Condition.Deafened, Condition.Enfeebled, Condition.Sickened],
        ["mercy-grace"] = [Condition.Clumsy, Condition.Grabbed, Condition.Paralyzed],
        ["mercy-mind"] = [Condition.Fleeing, Condition.Frightened, Condition.Stupefied],
    };

    internal const string Mercy = "mercy", Security = "security";

    internal static IReadOnlyList<ActionOption> LayOnHandsOptions(ICharacter actor) => Merciful(actor).Any()
        ? [new("heal", "1 action", "Heal or harm the target."),
            new(Mercy, "2 actions", $"Also try to counteract one condition: {string.Join(", ", Merciful(actor)).ToLowerInvariant()}.")]
        : [];

    internal static IReadOnlyList<ActionOption> ShieldOptions(ICharacter actor) => RosterFeats.Has(actor, Security)
        ? [new("aura", "1 action", "Allies in your aura are shielded while your shield is raised."),
            new(Security, "2 actions", "One ally in your aura is also shielded for 1 minute, wherever it goes.")]
        : [];

    private static IEnumerable<Condition> Merciful(ICharacter actor) => Mercies.Where(mercy => RosterFeats.Has(actor, mercy.Key)).SelectMany(mercy => mercy.Value);

    /// <summary>The effects on the target a mercy could end.</summary>
    internal static IReadOnlyList<CounteractTarget> Afflicting(ICharacter actor, ICharacter target)
        => target.TeamId == actor.TeamId ? CounteractQuery.Imposing(target, Merciful(actor)) : [];

    /// <summary>The effect to counteract, or null when the player backs out.</summary>
    internal static async Task<CounteractTarget?> PickAffliction(EncounterRuntime runtime, ICharacter actor, ICharacter target)
    {
        var effects = Afflicting(actor, target);
        if (effects.Count < 2) return effects.FirstOrDefault();
        string pick = await runtime.Choices.RequestOption(actor, "Mercy", effects.Select(effect => effect.Name).Distinct().ToList());
        return effects.FirstOrDefault(effect => effect.Name == pick);
    }
}

/// <summary>Divine Health: +2 status against diseases and poisons, and a success is a critical success. Allies in the aura get +1.</summary>
public sealed class DivineHealthFeat : CharacterFeature
{
    internal const string Id = "divine-health";
}

/// <summary>What Divine Health gives one hero: its own bonus, or an ally champion's aura.</summary>
internal sealed class DivineHealthAura(ICharacter owner) : IRuleEventHandler<SavingThrowContext>, IRuleEventHandler<PersistentRecoveryContext>, IRuleEventHandler<DegreeAdjustmentContext>
{
    private const int Own = 2, Aura = 1;
    private const string Name = "Divine Health";

    internal static IDisposable Bind(ICharacter hero)
    {
        var aura = new DivineHealthAura(hero);
        hero.RuleEvents.Subscribe<SavingThrowContext>(aura, RuleEventPriority.Bonus);
        hero.RuleEvents.Subscribe<PersistentRecoveryContext>(aura, RuleEventPriority.Bonus);
        hero.RuleEvents.Subscribe<DegreeAdjustmentContext>(aura, RuleEventPriority.Normal);
        return new Release(() =>
        {
            hero.RuleEvents.Unsubscribe<SavingThrowContext>(aura);
            hero.RuleEvents.Unsubscribe<PersistentRecoveryContext>(aura);
            hero.RuleEvents.Unsubscribe<DegreeAdjustmentContext>(aura);
        });
    }

    private int Bonus() => RosterFeats.Has(owner, DivineHealthFeat.Id) ? Own
        : CombatantQuery.RegistryOf(owner)?.All.Any(ally => ally != owner && ally.TeamId == owner.TeamId && ally.Health?.IsAlive == true
            && RosterFeats.Has(ally, DivineHealthFeat.Id) && ChampionActions.InAura(ally, owner)) == true ? Aura : 0;

    private static bool IsAilment(BaseAction? source) => source?.Traits?.HasTraitById("disease") == true || source?.Traits?.HasTraitById("poison") == true;

    public void HandleEvent(SavingThrowContext save)
    {
        if (save.Saver == owner && IsAilment(save.SourceAction) && Bonus() is > 0 and var bonus)
            save.Modifiers.Add(ModifierType.Status, bonus, Name);
    }

    public void HandleEvent(PersistentRecoveryContext check)
    {
        if (check.Creature == owner && check.Type == DamageType.Poison && Bonus() is > 0 and var bonus) check.Modifiers.Add(ModifierType.Status, bonus, Name);
    }

    public void HandleEvent(DegreeAdjustmentContext save)
    {
        if (save.Actor != owner || save.CheckType != DegreeCheckType.SavingThrow || save.AdjustedDegree != DegreeOfSuccess.Success
            || !IsAilment(save.SourceAction) || !RosterFeats.Has(owner, DivineHealthFeat.Id)) return;
        save.AdjustedDegree = DegreeOfSuccess.CriticalSuccess; save.AdjustmentSource = Name;
    }

    private sealed class Release(Action dispose) : IDisposable { public void Dispose() => dispose(); }
}

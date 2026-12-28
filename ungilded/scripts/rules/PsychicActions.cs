using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Grid;
using PF2e.Spellcasting.Effects;
using PF2e.Utilities;
using Ungilded.Combat;

namespace Ungilded.Rules;

/// <summary>The psychic's Silent Whisper amps and psyche actions. <see cref="ClassAction"/> has paid their cost.</summary>
internal static class PsychicActions
{
    private const string Stride = "stride", Step = "step", Strike = "strike", Shove = "shove", Trip = "trip";
    private const int AttackRank = 4;

    internal static readonly IReadOnlyList<ActionOption> MessageOptions =
    [
        new(Stride, "Stride", "Your ally Strides as a reaction."),
        new(Step, "Step", "Your ally Steps as a reaction."),
    ];

    private static readonly IReadOnlyList<ActionOption> AttackOptions =
    [
        .. MessageOptions,
        new(Strike, "Strike", "Your ally Strikes a foe you pick, as a reaction."),
        new(Shove, "Shove", "Your ally Shoves a foe you pick, as a reaction."),
        new(Trip, "Trip", "Your ally Trips a foe you pick, as a reaction."),
    ];

    /// <summary>From 4th rank the ally can also attack.</summary>
    internal static IReadOnlyList<ActionOption> MessagesOf(ICharacter psychic) => Rank(psychic) >= AttackRank ? AttackOptions : MessageOptions;

    internal static int Rank(ICharacter psychic) => (psychic.StatProvider.Level + 1) / 2;

    /// <summary>What an unleashed psyche adds to the damage of a spell without a duration.</summary>
    internal static int PsycheBonus(ICharacter psychic) => WayfarerFeature.State(psychic).PsycheTurns > 0 ? 2 * Rank(psychic) : 0;

    /// <summary>A psi cantrip that is not a <see cref="SpellCastAction"/> still counts as a spell cast this turn.</summary>
    internal static void MarkCast(ICharacter psychic)
    {
        WayfarerFeature.State(psychic).SpellCastThisTurn = true;
        FeatEncounter.State(psychic).LastSpellSequence = psychic.Combat.ActionSequence;
    }

    /// <summary>The psyche goes quiet: stupefied 1 for 2 rounds, and no Unleash Psyche until then.</summary>
    internal static void EndPsyche(ICharacter psychic)
    {
        var state = WayfarerFeature.State(psychic);
        if (state.PsycheTurns <= 0) return;
        state.PsycheTurns = 0; state.PsycheRecovery = 2;
        psychic.Conditions?.AddCondition(ConditionDatabase.Instance.Stupefied, value: 1, duration: 2, source: psychic);
    }

    internal static void CalculateThreats(ICharacter actor) => SpellEffects.Apply(new SpellEffectDefinition
    {
        Id = "calculate-threats", Name = "Calculate Threats", Duration = SpellEffectDuration.UntilCasterTurnStart,
        Grants = { new ModifierGrant(StatType.AC, ModifierType.Circumstance, 2), new ModifierGrant(StatType.Reflex, ModifierType.Circumstance, 2) },
    }, actor, actor);

    internal static bool CanMessage(ICharacter actor, ICharacter? ally, string? option)
    {
        if (ally == null) return true;
        return ally != actor && ally.Health?.IsAlive == true && ally.Actions?.ReactionAvailable == true && ally.Conditions?.AreReactionsBlocked() != true
            && (option == null ? MessagesOf(actor).Any(way => HasRoom(EncounterRuntime.Of(actor), ally, way.Key)) : HasRoom(EncounterRuntime.Of(actor), ally, option));
    }

    private static bool HasRoom(EncounterRuntime? runtime, ICharacter ally, string option)
        => IsAttack(option) ? Foes(runtime, ally, option).Count > 0 : Squares(runtime, ally, option).Count > 0;

    private static bool IsAttack(string? option) => option is Strike or Shove or Trip;

    /// <summary>What the ally does, down to its square or foe. Null when the player backs out.</summary>
    internal static async Task<ClassActionBody?> ChooseMessage(EncounterRuntime runtime, ICharacter actor, ICharacter ally, string? option)
    {
        if (!IsAttack(option))
            return await PickSquare(runtime, actor, ally, option) is { } square ? owner => AmpedMessage(owner, actor, ally, option, square) : null;
        var foes = Foes(runtime, ally, option!);
        if ((foes.Count == 1 ? foes[0] : await runtime.Choices.RequestTarget(actor, foes)) is not { } foe) return null;
        return owner => Attack(owner, actor, ally, foe, option!);
    }

    private static List<ICharacter> Foes(EncounterRuntime? runtime, ICharacter ally, string option)
        => (runtime?.World.Registry?.All ?? []).Where(foe => foe.TeamId != ally.TeamId && foe.Health?.IsAlive == true && option switch
        {
            Strike => ReachRules.IsWithinReach(ally, foe, WeaponAttackCalculator.ResolveWeapon(ally).GetRangeInTiles()) && CoverHelper.HasLineOfEffectBetween(ally, foe),
            Shove => ReachRules.IsWithinReach(ally, foe, 1) && FreeShove().CanPerform(ally, foe),
            _ => new TripAction().CanAttemptSubordinate(ally, foe),
        }).ToList();

    private static ShoveAction FreeShove() => new() { ActionName = "Shove", ActionCostCount = 0, IsFreeAction = true, RequiresTarget = true };

    private static async Task<ActionExecutionResult> Attack(EncounterRuntime runtime, ICharacter actor, ICharacter ally, ICharacter foe, string option)
    {
        MarkCast(actor);
        if (!ally.Actions.TryConsumeReaction()) return ActionExecutionResult.Disrupted;
        // A reaction on another creature's turn takes no multiple attack penalty and adds none.
        int attacks = ally.Combat.AttacksMadeThisTurn;
        ally.Combat.SetAttackCount(0);
        try
        {
            var shove = FreeShove();
            shove.Runtime = runtime;
            if (option == Strike) await StrikeResolver.ExecuteStrike(ally, foe, new StrikeAction { Runtime = runtime }, actionName: "Amped Message", mapOverride: 0);
            else if (option == Trip) await new TripAction { ActionName = "Trip", Runtime = runtime }.ExecuteSubordinateAsync(ally, foe, map: 0);
            else await shove.ExecuteWithResultAsync(ally, foe);
        }
        finally { ally.Combat.SetAttackCount(attacks); }
        return ActionExecutionResult.Completed;
    }

    private static async Task<PF2e.Vector2Int?> PickSquare(EncounterRuntime runtime, ICharacter actor, ICharacter ally, string? option)
    {
        var squares = Squares(runtime, ally, option);
        return squares.Count switch { 0 => null, 1 => squares[0], _ => await runtime.Choices.RequestDestination(actor, ally, squares) };
    }

    private static List<PF2e.Vector2Int> Squares(EncounterRuntime? runtime, ICharacter ally, string? option)
    {
        if (runtime?.MovementPolicy.Grid is not { } grid) return [];
        if (option == Step)
            return grid.GetNeighbors(ally.GridPosition).Where(square => FreeStep().CanPerformAt(ally, square, grid)).ToList();
        if (MoveLegality.StrideBlockedReason(ally) != null) return [];
        return Pathfinder.FindReachableTiles(grid, MovementActions.BuildRequest(ally, MovementActions.SpeedInTiles(ally)))
            .Where(tile => tile.Value.Cost > 0 && grid.CanCreatureFit(tile.Key, ally.TileWidth, ignore: ally)).OrderBy(tile => tile.Value.Cost)
            .Select(tile => tile.Key).ToList();
    }

    private static async Task<ActionExecutionResult> AmpedMessage(EncounterRuntime runtime, ICharacter actor, ICharacter ally, string? option, PF2e.Vector2Int square)
    {
        MarkCast(actor);
        if (MovementActions.Of(runtime) is not { } movement || !ally.Actions.TryConsumeReaction()) return ActionExecutionResult.Disrupted;
        var moved = option == Step ? await movement.ExecuteStep(ally, square, FreeStep())
            : await movement.ExecuteReadiedStride(ally, square, new StrideAction { ActionCostCount = 0, IsFreeAction = true });
        return moved == ActionExecutionResult.Completed ? moved : ActionExecutionResult.Disrupted;
    }

    private static StepAction FreeStep() => new() { ActionCostCount = 0, IsFreeAction = true };
}

using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Utilities;

namespace Ungilded.Rules;

/// <summary>The magus's own actions (Impossible Magic). <see cref="ClassAction"/> has paid their cost.</summary>
internal static class MagusActions
{
    private const int FullSpeedRank = 5;

    private static int Rank(ICharacter actor) => (actor.StatProvider.Level + 1) / 2;

    /// <summary>The spell <paramref name="option"/> names, or the first one a Spellstrike could carry.</summary>
    internal static SpellstrikeSpells.Choice? ChosenSpell(ICharacter actor, string? option)
        => SpellstrikeSpells.Available(actor).FirstOrDefault(spell => option == null || spell.Key == option);

    internal static bool CanSpellstrike(ICharacter actor, ICharacter? target, string? option)
        => ChosenSpell(actor, option) is { } spell && new SpellstrikeAction { Spell = spell }.CanPerform(actor, target);

    /// <summary>Core casts the chosen spell into the Strike and pays the actions and the slot.</summary>
    internal static async Task<ActionExecutionResult> Spellstrike(EncounterRuntime runtime, ICharacter actor, ICharacter target, ClassAction action)
    {
        if (ChosenSpell(actor, action.Option) is not { } spell) return ActionExecutionResult.Rejected;
        var result = await new SpellstrikeAction { Spell = spell, Source = action, Runtime = runtime }.ExecuteWithResultAsync(actor, target);
        if (result == ActionExecutionResult.Rejected) return result;
        var state = WayfarerFeature.State(actor);
        state.SpellstrikeReady = false; state.SpellCastThisTurn = true;
        state.SpellTypes = spell.Damage(actor) is { NumberOfDice: > 0 } ? [spell.DamageType] : [];
        return result;
    }

    internal static async Task<ActionExecutionResult> DimensionalAssault(EncounterRuntime runtime, ICharacter actor, ICharacter target, BaseAction action,
        PF2e.Vector2Int landing)
    {
        runtime.MovementPolicy.Grid.MoveCreature(actor, landing);
        Recharge(actor);
        return await StrikeExecution.ResolveAsync(done => StrikeResolver.ExecuteStrike(actor, target, action, onComplete: done));
    }

    /// <summary>The square Dimensional Assault lands on: the player's pick, or the nearest one for everyone else.</summary>
    internal static async Task<PF2e.Vector2Int?> PickLanding(EncounterRuntime runtime, ICharacter actor, ICharacter target)
    {
        var squares = Landings(runtime, actor, target);
        if (squares.Count == 0) return null;
        return squares.Count == 1 || !runtime.Choices.AnswersDestination ? squares[0] : await runtime.Choices.RequestDestination(actor, target, squares);
    }

    /// <summary>A conflux spell of one or more actions recharges Spellstrike.</summary>
    internal static void Recharge(ICharacter actor)
    {
        var state = WayfarerFeature.State(actor);
        state.SpellstrikeReady = true; state.SpellCastThisTurn = true; state.SpellTypes = [];
    }

    /// <summary>The nearest free square in reach of <paramref name="target"/> that Dimensional Assault can take the actor to, or null.</summary>
    internal static PF2e.Vector2Int? Landing(EncounterRuntime? runtime, ICharacter actor, ICharacter target)
        => Landings(runtime, actor, target) is { Count: > 0 } squares ? squares[0] : null;

    /// <summary>Every free square in reach of <paramref name="target"/> that Dimensional Assault can take the actor to, nearest first.</summary>
    private static List<PF2e.Vector2Int> Landings(EncounterRuntime? runtime, ICharacter actor, ICharacter target)
    {
        var grid = runtime?.MovementPolicy.Grid;
        if (grid == null || target == null) return new();
        int speed = Ungilded.Combat.MovementActions.SpeedInTiles(actor), range = Rank(actor) >= FullSpeedRank ? speed : speed / 2;
        var origin = actor.GridPosition;
        int Distance(PF2e.Vector2Int square) => AreaCalculator.GetPF2eDistance(origin, actor.TileWidth, square, actor.TileWidth);
        var squares = new List<PF2e.Vector2Int>();
        for (int dx = -actor.TileWidth; dx <= target.TileWidth; dx++)
            for (int dy = -actor.TileWidth; dy <= target.TileWidth; dy++)
                squares.Add(target.GridPosition + new PF2e.Vector2Int(dx, dy));
        return squares.Where(square => Distance(square) <= range && grid.CanCreatureFit(square, actor.TileWidth, ignore: actor)
                && runtime!.Spatial.HasLineOfEffect?.Invoke(origin, square) != false)
            .Distinct().OrderBy(Distance).ToList();
    }

    /// <summary>Enter the stance. After a spell this turn, its damage may take a type that spell could deal.</summary>
    internal static ActionExecutionResult ArcaneCascade(EncounterRuntime runtime, ICharacter actor, string? option)
    {
        WayfarerFeature.State(actor).CascadeDamage = CascadeTypes(actor).FirstOrDefault(type => type.ToString() == option, DamageType.Force);
        return StanceRules.EnterStance(runtime, actor, ArcaneCascadeFeature.StanceId) ? ActionExecutionResult.Completed : ActionExecutionResult.Disrupted;
    }

    internal static IReadOnlyList<DamageType> CascadeTypes(ICharacter actor)
    {
        var state = WayfarerFeature.State(actor);
        var types = new List<DamageType> { DamageType.Force };
        if (!state.SpellCastThisTurn) return types;
        if (state.SpellTypes != null) types.AddRange(state.SpellTypes);
        else if (SpellCastHistory.Last(actor) is { } cast)
        {
            if (cast.Spell?.DamageFormula is { NumberOfDice: > 0 }) types.Add(cast.Spell.DamageType);
            types.AddRange(cast.DamageTypesDealt);
        }
        return types.Where(type => type != DamageType.Untyped).Distinct().ToList();
    }
}

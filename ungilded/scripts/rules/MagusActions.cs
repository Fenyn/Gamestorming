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

    /// <summary>The damage Ignition adds to a Spellstrike: its melee d6s, one more each rank.</summary>
    internal static DiceFormula IgnitionDamage(ICharacter actor) => new(Rank(actor) + 1, 6, 0);

    /// <summary>One melee Strike that carries Ignition. Both attacks count toward the penalty after the Spellstrike.</summary>
    internal static async Task<ActionExecutionResult> Spellstrike(ICharacter actor, ICharacter target, BaseAction action)
    {
        var state = WayfarerFeature.State(actor);
        state.SpellstrikeReady = false; state.Spellstriking = true; state.SpellCastThisTurn = true; state.SpellTypes = [DamageType.Fire];
        void Burn(StrikeContext strike)
        {
            if (strike.Degree == DegreeOfSuccess.CriticalSuccess && strike.Defender?.Health?.IsDead == false)
                strike.Defender.Conditions?.ApplyPersistentDamage(new DiceFormula(Rank(actor), 6, 0), DamageType.Fire, actor);
        }
        try { return await StrikeExecution.ResolveAsync(done => StrikeResolver.ExecuteStrike(actor, target, action, onHit: Burn, onComplete: done)); }
        finally { state.Spellstriking = false; actor.Combat.IncrementAttackCount(); }
    }

    internal static async Task<ActionExecutionResult> DimensionalAssault(EncounterRuntime runtime, ICharacter actor, ICharacter target, BaseAction action)
    {
        if (Landing(runtime, actor, target) is not { } landing) return ActionExecutionResult.Disrupted;
        runtime.MovementPolicy.Grid.MoveCreature(actor, landing);
        Recharge(actor);
        return await StrikeExecution.ResolveAsync(done => StrikeResolver.ExecuteStrike(actor, target, action, onComplete: done));
    }

    /// <summary>A conflux spell of one or more actions recharges Spellstrike.</summary>
    internal static void Recharge(ICharacter actor)
    {
        var state = WayfarerFeature.State(actor);
        state.SpellstrikeReady = true; state.SpellCastThisTurn = true; state.SpellTypes = [];
    }

    /// <summary>The nearest free square in reach of <paramref name="target"/> that Dimensional Assault can take the actor to, or null.</summary>
    internal static PF2e.Vector2Int? Landing(EncounterRuntime? runtime, ICharacter actor, ICharacter target)
    {
        var grid = runtime?.MovementPolicy.Grid;
        if (grid == null || target == null) return null;
        int speed = Ungilded.Combat.MovementActions.SpeedInTiles(actor), range = Rank(actor) >= FullSpeedRank ? speed : speed / 2;
        var origin = actor.GridPosition;
        int Distance(PF2e.Vector2Int square) => AreaCalculator.GetPF2eDistance(origin, actor.TileWidth, square, actor.TileWidth);
        var squares = new List<PF2e.Vector2Int>();
        for (int dx = -actor.TileWidth; dx <= target.TileWidth; dx++)
            for (int dy = -actor.TileWidth; dy <= target.TileWidth; dy++)
                squares.Add(target.GridPosition + new PF2e.Vector2Int(dx, dy));
        return squares.Where(square => Distance(square) <= range && grid.CanCreatureFit(square, actor.TileWidth, ignore: actor)
                && runtime!.Spatial.HasLineOfEffect?.Invoke(origin, square) != false)
            .OrderBy(Distance).Select(square => (PF2e.Vector2Int?)square).FirstOrDefault();
    }

    /// <summary>Enter the stance. After a spell this turn, its damage may take a type that spell could deal.</summary>
    internal static async Task<ActionExecutionResult> ArcaneCascade(EncounterRuntime runtime, ICharacter actor)
    {
        var state = WayfarerFeature.State(actor);
        var types = CascadeTypes(actor);
        var chosen = DamageType.Force;
        if (types.Count > 1)
        {
            string pick = await runtime.Choices.RequestOption(actor, "Arcane Cascade damage", types.Select(type => type.ToString()).ToList());
            chosen = types.FirstOrDefault(type => type.ToString() == pick, DamageType.Force);
        }
        state.CascadeDamage = chosen;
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

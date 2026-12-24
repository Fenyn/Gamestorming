using System.Collections.Generic;
using System.Threading.Tasks;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// The single BattleEvent seam for the player action executors. It owns the
/// <see cref="BattleRunner"/> and holds the emission patterns that more than one executor needs
/// (damage, HP outcomes, position syncs), so player turns animate exactly like
/// <c>AITurnExecutor</c>'s turns. Deaths are the runner's: it follows a lethal DamageDealt with the
/// CreatureDied.
/// </summary>
internal sealed class BattleEventEmitter
{
    private readonly BattleRunner _runner;

    internal BattleEventEmitter(BattleRunner runner) => _runner = runner;

    /// <summary>The runner's event channel. Executors subscribe here, not to the static facades.</summary>
    internal EncounterEvents Channel => _runner.Events;

    /// <summary>The runner's runtime. Null for a runner built outside every runtime.</summary>
    internal EncounterRuntime? Runtime => _runner.Runtime;

    /// <summary>The outcome the runner's journal recorded for this damage instance, or null.</summary>
    internal DamageOutcome? OutcomeFor(DamageResult? damage) => _runner.OutcomeFor(damage);

    /// <summary>Emit one prepared event to the presenter.</summary>
    internal async Task Emit(BattleEvent evt)
    {
        await _runner.Emit(evt);
        if (evt.Type == BattleEventType.MovementCompleted) SnaggingStrikeFeature.ClearOutOfReach();
    }

    /// <summary>Emit a simple event that carries only a type, actors and a log line.</summary>
    internal Task Emit(BattleEventType type, ICharacter? source = null,
        ICharacter? target = null, string? description = null)
        => _runner.Emit(type, source, target, description);

    /// <summary>
    /// Emit the DamageDealt every damage source funnels through (strikes, spell outcomes).
    /// <paramref name="result"/> claims that damage instance from the runner's journal;
    /// without it the event claims every HP loss the target has waiting. The optional
    /// <paramref name="description"/> preserves each caller's exact log text.
    /// </summary>
    internal Task EmitDamage(ICharacter source, ICharacter target, int damage,
        DamageType? type = null, DegreeOfSuccess? degree = null, string? description = null,
        DamageResult? result = null)
        => _runner.Emit(new BattleEvent
        {
            Type = BattleEventType.DamageDealt,
            Source = source,
            Target = target,
            IntValue = damage,
            DamageType = type,
            Degree = degree,
            Damage = result,
            Description = description ?? $"{target.Name} takes {damage} damage"
        });

    /// <summary>The AttackRolled and DamageDealt events of one resolved strike, recorded on the
    /// runner's channel so the host does not present it again. The runner adds the CreatureDied of
    /// a kill.</summary>
    internal async Task EmitStrike(ICharacter attacker, ICharacter target, StrikeContext strike)
    {
        Channel.RecordStrikePresented(strike);
        // A reaction can turn a Strike to another creature.
        target = strike.Defender ?? target;
        string name = strike.StrikeName ?? strike.WeaponName;
        string roll = strike.ConcealmentMiss
            ? "concealment flat check failed → miss"
            : $"d20({strike.D20Roll})+{strike.EffectiveBonus}={strike.Total} vs AC {strike.TargetAC} → {strike.Degree}";
        await Emit(new BattleEvent
        {
            Type = BattleEventType.AttackRolled,
            Source = attacker,
            Target = target,
            Degree = strike.Degree,
            Description = $"{attacker.Name} Strikes {target.Name} with {name}: {roll}"
        }.WithStrike(strike));

        if (strike.Hit && strike.DamageResult != null)
        {
            int damage = strike.DamageResult.TotalDamage;
            // The degree rides along so the view can style a crit.
            await EmitDamage(attacker, target, damage, type: strike.DamageResult.DamageType, degree: strike.Degree,
                description: $"{target.Name} takes {damage} {strike.DamageResult.DamageType} damage",
                result: strike.DamageResult);
        }
    }

    /// <summary>
    /// Present the HP outcomes an engine action applied inside itself (skill actions, Sudden
    /// Charge): one event per damage, HP loss or heal outcome the runner has not presented, in
    /// engine order. The runner watches every combatant of its runtime, so every target has outcomes.
    /// </summary>
    internal Task EmitHpDelta(ICharacter actor, ICharacter target)
        => target.Health == null ? Task.CompletedTask : _runner.EmitPendingAsync(target, actor);

    /// <summary>Compatibility overload for callers that still pass the HP before the action.
    /// <paramref name="preHp"/> is ignored; use <see cref="EmitHpDelta(ICharacter, ICharacter)"/>.</summary>
    internal Task EmitHpDelta(ICharacter actor, ICharacter target, int preHp) => EmitHpDelta(actor, target);

    /// <summary>
    /// Emit the presenter's move pair for a completed position change (Step, forced movement, tumble,
    /// charge). Emits a MovementStarted (2-point path for a slide) + MovementCompleted only when the
    /// tile actually changed, so UnitVisual3D lands on the new GridPosition. The HP outcomes the
    /// engine recorded before the move play first, and the move event carries the movement outcomes
    /// the engine recorded, so the presentation keeps engine order.
    /// </summary>
    internal async Task EmitPositionSync(ICharacter character, PF2eVec from, string? description = null)
    {
        if (character.GridPosition == from) return;

        long moved = _runner.PendingMovementSequence(character);
        if (moved > 0) await _runner.EmitPendingBeforeAsync(moved);
        await _runner.Emit(new BattleEvent
        {
            Type = BattleEventType.MovementStarted,
            Source = character,
            Path = new List<PF2eVec> { from, character.GridPosition },
            Description = description ?? $"{character.Name} moves"
        });
        await _runner.Emit(BattleEventType.MovementCompleted, source: character);
        SnaggingStrikeFeature.ClearOutOfReach();
    }
}

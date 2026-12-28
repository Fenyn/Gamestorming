using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.CompilerServices;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting.Effects;
using PF2e.Utilities;

namespace Ungilded.Rules;

/// <summary>The Silent Whisper's surface psi cantrip: a lock on one of a foe's actions. The foe pays for using it on its next turn.</summary>
internal static class ForbiddenThought
{
    internal const string Id = "forbidden-thought", Amped = "amped-forbidden-thought";
    private const string Strike = "strike", Stride = "stride", Cast = "cast", Special = "special";

    internal static readonly IReadOnlyList<ActionOption> Locks =
    [
        new(Strike, "Strike", "The lock answers a Strike."),
        new(Stride, "Stride", "The lock answers a Stride."),
        new(Cast, "Cast a Spell", "The lock answers any spell the foe casts."),
        new(Special, "Special action", "The lock answers one special action. Pick it after the foe."),
    ];

    internal static bool CanLock(ICharacter? foe, string? option)
        => foe == null || !TemporaryImmunityRules.IsImmune(foe, Id) && (option != Special || SpecialActions(foe).Count > 0);

    /// <summary>The names of the actions only this creature has.</summary>
    private static List<string> SpecialActions(ICharacter foe) => (foe.Features?.GetAllGrantedActions() ?? [])
        .Where(action => !action.IsReaction && action is not (SpellAction or StrikeAction or StrideAction) && !string.IsNullOrEmpty(action.ActionName))
        .Select(action => action.ActionName).Distinct().ToList();

    /// <summary>What the lock answers, or null when the player backs out.</summary>
    internal static async Task<ClassActionBody?> Choose(ClassAction action, EncounterRuntime runtime, ICharacter psychic, ICharacter foe)
    {
        string? special = null;
        if (action.Option == Special && (special = await runtime.Choices.RequestOption(psychic, action.ActionName, SpecialActions(foe))) == null) return null;
        return _ =>
        {
            Lock(action, psychic, foe, special);
            return Task.FromResult(ActionExecutionResult.Completed);
        };
    }

    private static bool Answers(BaseAction? used, string? option, string? special) => option switch
    {
        Strike => used is StrikeAction,
        Stride => used is StrideAction,
        Cast => used is SpellAction,
        _ => used?.ActionName == special,
    };

    private static void Lock(ClassAction action, ICharacter psychic, ICharacter foe, string? special)
    {
        PsychicActions.MarkCast(psychic);
        int rank = PsychicActions.Rank(psychic), bonus = PsychicActions.PsycheBonus(psychic);
        TemporaryImmunityRules.Apply(foe, Id, TimeSpan.FromMinutes(1));
        if (EffectImmunityLog.Blocks(foe, action)) return;
        SpellEffects.Apply(new SpellEffectDefinition
        {
            Id = Id, Name = "Forbidden Thought", Harmful = true, Duration = SpellEffectDuration.UntilTargetNextTurnEnd,
            Grants =
            {
                new CallbackGrant($"Locked: {special ?? Locks.First(way => way.Key == action.Option).Name}",
                    (effect, _) => Watches.AddOrUpdate(effect, new Watch(effect, used => Answers(used, action.Option, special),
                        () => Punish(action, psychic, foe, rank, bonus))),
                    (effect, _) => { if (Watches.TryGetValue(effect, out var watch)) watch.Release(); }),
            },
        }, foe, psychic);
    }

    private static readonly ConditionalWeakTable<SpellEffectInstance, Watch> Watches = new();

    /// <summary>Waits for the locked action on the foe's own turn, and answers it once.</summary>
    private sealed class Watch
    {
        private readonly SpellEffectInstance _effect;
        private readonly Func<BaseAction?, bool> _locked;
        private readonly Func<Task> _punish;
        private readonly EncounterRuntime? _runtime;
        private bool _done;

        internal Watch(SpellEffectInstance effect, Func<BaseAction?, bool> locked, Func<Task> punish)
        {
            (_effect, _locked, _punish) = (effect, locked, punish);
            _runtime = EncounterRuntime.Of(effect.Owner);
            if (_runtime != null) _runtime.Events.ActionCommitted += Answer;
        }

        internal void Release() { if (_runtime != null) _runtime.Events.ActionCommitted -= Answer; }

        private void Answer(ActionOccurrence used)
        {
            if (_done || used.Actor != _effect.Owner || used.IsReaction || _runtime!.World.Turns?.CurrentTurn?.Character != _effect.Owner || !_locked(used.Action)) return;
            _done = true;
            _runtime.Start(async () => { await _punish(); SpellEffects.End(_effect); });
        }
    }

    /// <summary>2d6 mental damage, and 1d6 for each rank above 1, with a basic Will save. Amped, a failure also stuns.</summary>
    private static async Task Punish(ClassAction action, ICharacter psychic, ICharacter foe, int rank, int bonus)
    {
        if (foe.Health?.IsAlive != true || EncounterRuntime.Of(foe) is not { } runtime) return;
        var degree = await FeatureSaveResolver.ResolveAsync(psychic, foe, SavingThrow.Will, StatsCalculator.CalculateSpellDC(psychic), action,
            incomingDamageType: DamageType.Mental);
        int damage = ChampionActions.BasicSave(runtime.Random.Roll(new DiceFormula(1 + rank, 6, bonus)).Total, degree);
        if (damage > 0)
            await runtime.Reactions.DeliverDamage(psychic, foe, new DamageResult { TotalDamage = damage, DamageType = DamageType.Mental,
                DamageLabel = "Forbidden Thought", Source = psychic, Cause = DamageCause.Spell, SavingThrowType = SavingThrow.Will });
        if (action.Spec.Id == Amped && degree <= DegreeOfSuccess.Failure && foe.Health.IsAlive)
            foe.Conditions?.AddCondition(ConditionDatabase.Instance.Stunned, 1, source: psychic);
    }
}

using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting.Effects;
using PF2e.Utilities;
using Ungilded.Combat;

namespace Ungilded.Rules;

/// <summary>The Silent Whisper's deepest psi cantrip: one thought that spreads from creature to creature.</summary>
internal static class ContagiousIdea
{
    internal const string Id = "contagious-idea", Amped = "amped-contagious-idea", Terrifying = "terrifying";
    private const string Pleasant = "pleasant", Spread = "Spread the thought", Stop = "Stop here";
    private const int Range = 6, BaseRank = 5;

    internal static readonly IReadOnlyList<ActionOption> Thoughts =
    [
        new(Terrifying, "Terrifying thought", "Will save against frightened 2. Frightened 1 on a success, 3 on a critical failure."),
        new(Pleasant, "Pleasant thought", "Temporary HP for 1 minute."),
    ];

    internal static bool CanPlant(ICharacter psychic, ICharacter? target, string? option) => target == null
        || target != psychic && target.Health?.IsAlive == true && (option != Terrifying || !TemporaryImmunityRules.IsImmune(target, Id));

    /// <summary>The chain of creatures the player picks, one jump at a time, or null when the player backs out.</summary>
    internal static async Task<ClassActionBody?> Choose(ClassAction action, EncounterRuntime runtime, ICharacter psychic, ICharacter first)
    {
        var chain = new List<ICharacter> { first };
        for (int jumps = action.Spec.Id == Amped ? 2 : 1; jumps > 0; jumps--)
        {
            var next = Next(runtime, psychic, chain, action.Option!);
            if (next.Count == 0) break;
            string? way = await runtime.Choices.RequestOption(psychic, action.ActionName, Suits(psychic, next[0], action.Option!) ? [Spread, Stop] : [Stop, Spread]);
            if (way == null) return null;
            if (way == Stop) break;
            if (await runtime.Choices.RequestTarget(psychic, next) is not { } target) return null;
            chain.Add(target);
        }
        return owner => Plant(owner, action, psychic, chain);
    }

    /// <summary>The creatures the thought can reach from the last one: friends first for a pleasant thought, foes first otherwise.</summary>
    private static List<ICharacter> Next(EncounterRuntime runtime, ICharacter psychic, List<ICharacter> chain, string option)
        => (runtime.World.Registry?.All ?? []).Where(c => !chain.Contains(c) && CanPlant(psychic, c, option)
            && ReachRules.IsWithinReach(chain[^1], c, Range) && CoverHelper.HasLineOfEffectBetween(chain[^1], c))
            .OrderBy(c => Suits(psychic, c, option) ? 0 : 1).ToList();

    /// <summary>A friend for a pleasant thought, a foe for a terrifying one. A hero on Autobattle takes the first option and the first creature.</summary>
    private static bool Suits(ICharacter psychic, ICharacter target, string option) => (target.TeamId == psychic.TeamId) == (option == Pleasant);

    private static async Task<ActionExecutionResult> Plant(EncounterRuntime runtime, ClassAction action, ICharacter psychic, List<ICharacter> chain)
    {
        PsychicActions.MarkCast(psychic);
        foreach (var target in chain)
        {
            if (target.Health?.IsAlive != true || EffectImmunityLog.Blocks(target, action)) continue;
            if (action.Option == Pleasant) Soothe(psychic, target, action.Spec.Id == Amped);
            else await Frighten(action, psychic, target);
        }
        return ActionExecutionResult.Completed;
    }

    private static void Soothe(ICharacter psychic, ICharacter target, bool amped)
    {
        int amount = (BaseRank + Math.Max(0, PsychicActions.Rank(psychic) - BaseRank)) * (amped ? 2 : 1);
        SpellEffects.Apply(new SpellEffectDefinition
        {
            Id = Id, Name = "Pleasant Thought", Duration = SpellEffectDuration.Minutes, DurationValue = 1, Grants = { new TemporaryHitPointsGrant(amount) },
        }, target, psychic);
    }

    private static async Task Frighten(ClassAction action, ICharacter psychic, ICharacter target)
    {
        var degree = await FeatureSaveResolver.ResolveAsync(psychic, target, SavingThrow.Will, StatsCalculator.CalculateSpellDC(psychic), action);
        if (degree >= DegreeOfSuccess.Success) TemporaryImmunityRules.Apply(target, Id, TimeSpan.FromMinutes(1));
        int fear = degree switch { DegreeOfSuccess.CriticalSuccess => 0, DegreeOfSuccess.Success => 1, DegreeOfSuccess.Failure => 2, _ => 3 };
        if (fear > 0) target.Conditions?.AddCondition(ConditionDatabase.Instance.Frightened, fear, source: psychic);
    }
}

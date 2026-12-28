using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using PF2e.RuleEvents.Reactions;
using PF2e.Utilities;
using Ungilded.Combat;

namespace Ungilded.Rules;

/// <summary>Counter Performance: the bard performs against an auditory or visual effect, and each ally in range can use that result for its save.</summary>
public sealed class CounterPerformance : EncounterBoundFeature, IAlliedSaveReaction
{
    public const string Id = "counter-performance";
    private const int Range = 12, NaturalStep = 10;

    public CounterPerformance()
    {
        FeatureId = Id; DisplayName = "Counter Performance"; Category = FeatureCategory.ClassFeature; LevelRequirement = 1;
        Description = "Reaction when you or an ally within 60 feet saves against an auditory or visual effect: roll Performance. You and your allies in range use that roll in place of the save when it is better. Costs 1 Focus Point.";
    }

    public bool CanReact(ICharacter reactor, SaveReactionContext save)
        => save.Target?.TeamId == reactor.TeamId && save.Source != null && save.Source.TeamId != reactor.TeamId && InRange(reactor, save.Target)
            && reactor.Health?.IsAlive == true && reactor.Actions?.ReactionAvailable == true && reactor.Conditions?.AreReactionsBlocked() != true
            && reactor.Spellcasting?.HasFocusPoints == true && Answers(save.Action);

    private static bool Answers(BaseAction? effect) => effect?.Traits?.HasTraitById("auditory") == true || effect?.Traits?.HasTraitById("visual") == true;

    private static bool InRange(ICharacter bard, ICharacter ally)
        => AreaCalculator.GetPF2eDistance(bard.GridPosition, bard.TileWidth, ally.GridPosition, ally.TileWidth) <= Range;

    public bool ShouldAIUse(ICharacter reactor, SaveReactionContext save) => true;

    public ReactionPromptInfo GetPromptInfo(ICharacter reactor, SaveReactionContext save)
        => new() { Title = DisplayName, Description = $"Roll Performance against {save.Action?.ActionName ?? "the effect"}. Costs 1 Focus Point." };

    public async Task<int> ExecuteAsync(ICharacter reactor, SaveReactionContext save)
    {
        if (!reactor.Actions.TryConsumeReaction()) return 0;
        reactor.Spellcasting.ConsumeFocusPoint();
        var performance = await SkillCheckResolver.ResolveVsDCAsync(reactor, Skill.Performance, StatsCalculator.CalculateSpellDC(save.Source), false,
            checkLabel: DisplayName);
        int total = performance.Total + Natural(performance.D20Roll);
        var allies = CombatantQuery.ScanCombatants(CombatantQuery.RegistryOf(reactor), reactor, enemies: false, ally => ally.Health.IsAlive && InRange(reactor, ally));
        foreach (var ally in allies.Append(reactor).Distinct())
            ally.RuleEvents?.Subscribe(new Substitute(ally, save.Source, save.Action, save.Source.Combat?.ActionSequence ?? 0, total), RuleEventPriority.Final);
        return 0;
    }

    /// <summary>A natural 20 or 1 moves the result one degree, as ten points do.</summary>
    private static int Natural(int die) => die == 20 ? NaturalStep : die == 1 ? -NaturalStep : 0;

    /// <summary>Raises one ally's save against one effect to the bard's result. It leaves the ally once another action follows.</summary>
    private sealed class Substitute(ICharacter ally, ICharacter source, BaseAction effect, int sequence, int total) : IRuleEventHandler<SavingThrowContext>
    {
        public void HandleEvent(SavingThrowContext save)
        {
            bool same = save.Source == source && save.SourceAction?.ActionId == effect?.ActionId && (source.Combat?.ActionSequence ?? 0) == sequence;
            if (!same) { if (!save.IsPreview) ally.RuleEvents?.Unsubscribe(this); return; }
            int better = total - (save.EffectiveTotal + Natural(save.D20Roll));
            if (better > 0) save.Modifiers.Add(ModifierType.Untyped, better, "Counter Performance");
        }
    }
}

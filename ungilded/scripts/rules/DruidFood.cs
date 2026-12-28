using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Combat;

namespace Ungilded.Rules;

/// <summary>Cornucopia: the druid holds the food, and a creature next to the druid eats it with one Interact action.</summary>
internal static class DruidFood
{
    /// <summary>One piece for each spell rank. A new casting replaces what is left of the old one.</summary>
    internal static void Fill(ICharacter druid) => WayfarerFeature.State(druid).Food = (druid.StatProvider.Level + 1) / 2;

    internal static int Pieces(ICharacter druid) => WayfarerFeature.Find(druid)?.Class == "Druid" ? WayfarerFeature.State(druid).Food : 0;

    /// <summary>The druid whose food <paramref name="eater"/> can reach, or null.</summary>
    internal static ICharacter? Holder(ICharacter eater) => CombatantQuery.TargetsInRange(CombatantQuery.RegistryOf(eater), eater, 1, enemies: false)
        .Where(druid => Pieces(druid) > 0).OrderByDescending(druid => druid == eater).FirstOrDefault();
}

/// <summary>Eat pieces of the food until none is left or no Hit Points are missing.</summary>
public sealed class EatFoodAction : BaseAction
{
    public const string Id = "eat-cornucopia";
    public override bool SupportsExplicitExecutionResults => true;

    public EatFoodAction()
    {
        ActionId = Id; ActionName = "Eat"; ActionCostCount = 1; TargetMode = TargetMode.Allies;
        Description = "Interact: eat food from a cornucopia next to you. Each piece restores 1d6+4 HP. You eat until none is left or you are at full HP.";
        Traits = new TraitCollection(new[] { new TraitDefinition { TraitId = "manipulate", DisplayName = "Manipulate" } });
    }

    public override bool CanPerform(ICharacter actor, ICharacter target = null!)
        => base.CanPerform(actor, target) && actor.Health?.IsAlive == true && actor.Health.CurrentHP < actor.Health.MaxHP
            && CreatureLifeRules.IsLiving(actor) && DruidFood.Holder(actor) != null;

    public override void Execute(ICharacter actor, ICharacter target = null!) => RequireRuntime(actor).Lifetime.Track(ExecuteAsync(actor, target));
    public override async Task ExecuteAsync(ICharacter actor, ICharacter target = null!) => await ExecuteWithResultAsync(actor, target);

    public override async Task<ActionExecutionResult> ExecuteWithResultAsync(ICharacter actor, ICharacter target = null!)
    {
        if (actor == null || !CanPerform(actor)) return ActionExecutionResult.Rejected;
        var runtime = RequireRuntime(actor);
        if (!TryCommitCost(actor, out var failure)) return failure;
        if (!await CheckManipulateReactionAsync(actor)) return ActionExecutionResult.Disrupted;
        if (DruidFood.Holder(actor) is not { } druid) return ActionExecutionResult.Disrupted;
        var state = WayfarerFeature.State(druid);
        int healing = 0;
        while (state.Food > 0 && actor.Health.CurrentHP + healing < actor.Health.MaxHP) { state.Food--; healing += runtime.Random.Roll(new DiceFormula(1, 6, 4)).Total; }
        actor.Health.Heal(healing);
        return ActionExecutionResult.Completed;
    }
}

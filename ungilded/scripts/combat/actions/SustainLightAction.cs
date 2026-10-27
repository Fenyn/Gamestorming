using System.Runtime.CompilerServices;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Spellcasting.Zones.Light;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>Light's Sustain (1 action, concentrate): move one orb up to 60 feet, onto a square or
/// onto a willing creature there. Once per round per light.</summary>
internal sealed class SustainLightAction : BaseAction
{
    private static readonly ConditionalWeakTable<SpellLight, StrongBox<int>> SustainedRound = new();

    private readonly SpellLight _light;

    internal SustainLightAction(SpellLight light)
    {
        _light = light;
        ActionId = "sustain-light";
        ActionName = "Sustain Light";
        Description = "Move the light up to 60 feet, to a square or onto a willing creature.";
        ActionCostCount = 1;
        Traits = new TraitCollection(new[] { new TraitDefinition { TraitId = TraitIds.Concentrate, DisplayName = "Concentrate" } });
    }

    internal SpellLight Light => _light;

    private int Round => RuntimeFor(_light.Caster)?.World.Turns?.RoundNumber ?? 0;

    internal bool SustainedThisRound => SustainedRound.TryGetValue(_light, out var round) && round.Value == Round;

    public override bool CanPerform(ICharacter actor, ICharacter target = null!)
        => !_light.Ended && ReferenceEquals(actor, _light.Caster) && !SustainedThisRound && base.CanPerform(actor, target);

    public override string GetValidationErrorMessage(ICharacter actor, ICharacter target = null!)
        => SustainedThisRound ? "Already sustained this round" : base.GetValidationErrorMessage(actor, target);

    /// <summary>True when the light can move to <paramref name="tile"/>.</summary>
    internal bool InReach(PF2eVec tile)
        => PF2e.Utilities.AreaCalculator.GetPF2eDistance(_light.Position, tile) * PF2eRules.FeetPerTile <= SpellLights.LightMoveFeet;

    /// <summary>Spend the action and move the light. <paramref name="carrier"/> is the willing creature on the square, or null.</summary>
    internal ActionExecutionResult Move(ICharacter actor, PF2eVec tile, ICharacter? carrier)
    {
        if (!CanPerform(actor) || !InReach(tile)) return ActionExecutionResult.Rejected;
        var commitment = CommitCost(actor);
        if (commitment != ActionCommitResult.Committed)
            return commitment == ActionCommitResult.Disrupted ? ActionExecutionResult.Disrupted : ActionExecutionResult.Rejected;
        SustainedRound.AddOrUpdate(_light, new StrongBox<int>(Round));
        return SpellLights.Move(_light, tile, carrier) ? ActionExecutionResult.Completed : ActionExecutionResult.Disrupted;
    }

    public override bool SupportsExplicitExecutionResults => true;
    public override void Execute(ICharacter actor, ICharacter target = null!) { }
    public override Task ExecuteAsync(ICharacter actor, ICharacter target = null!) => Task.CompletedTask;
    public override Task<ActionExecutionResult> ExecuteWithResultAsync(ICharacter actor, ICharacter target = null!)
        => Task.FromResult(ActionExecutionResult.Rejected);
}

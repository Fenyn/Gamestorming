using System;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Events;

namespace Ungilded.Rules;

/// <summary>
/// Interact (1 action, manipulate): pick up the items this creature dropped when it fell
/// unconscious and take them back in hand. Items whose hand is now taken stay on the ground.
/// </summary>
public sealed class PickUpAction : BaseAction
{
    public PickUpAction()
    {
        ActionName = "Pick Up";
        ActionCostCount = 1;
        Description = "Interact: take back the items you dropped.";
        Traits = new TraitCollection(new[]
        {
            new TraitDefinition { TraitId = TraitIds.Manipulate, DisplayName = "Manipulate", Category = TraitCategory.ActionType },
        });
    }

    /// <summary>True while the creature has dropped items lying on the ground in its own encounter.</summary>
    public static bool HasDroppedItems(ICharacter actor) => EncounterRuntime.Of(actor)?.DroppedItems.HasDroppedItems(actor) == true;

    public override bool CanPerform(ICharacter actor, ICharacter target = null!)
        => base.CanPerform(actor, target) && RuntimeFor(actor)?.DroppedItems.HasDroppedItems(actor) == true;

    public override void Execute(ICharacter actor, ICharacter target = null!) => RequireRuntime(actor).Lifetime.Track(ExecuteAsync(actor, target));

    public override bool SupportsExplicitExecutionResults => true;

    public override Task ExecuteAsync(ICharacter actor, ICharacter target = null!)
        => ExecuteWithResultAsync(actor, target);

    public override async Task<ActionExecutionResult> ExecuteWithResultAsync(ICharacter actor, ICharacter target = null!)
    {
        if (actor == null || !CanPerform(actor)) return ActionExecutionResult.Rejected;
        var owner = RequireRuntime(actor);
        var commitment = CommitCost(actor);
        if (commitment == ActionCommitResult.Rejected) return ActionExecutionResult.Rejected;
        if (commitment == ActionCommitResult.Disrupted) return ActionExecutionResult.Disrupted;
        if (!await CheckManipulateReactionAsync(actor)) return ActionExecutionResult.Disrupted;
        int recovered = owner.RecoverDroppedItems(actor);
        owner.Events.Log($"{actor.Name} picks up {recovered} item{(recovered == 1 ? "" : "s")}", CombatLogSeverity.ActionHeader);
        return ActionExecutionResult.Completed;
    }
}

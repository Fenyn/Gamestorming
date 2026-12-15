using System;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Events;

namespace Ungilded.Rules;

/// <summary>
/// Interact (1 action, manipulate): pick up one item this creature dropped when it fell
/// unconscious and take it back in hand: the main hand first, then a shield, then the off hand
/// (<see cref="EncounterDroppedItemsRecovery.RecoverDroppedItem"/>). Each item is its own Interact,
/// so a sword and a shield cost 1 action each. An item whose hand is now taken stays on the ground.
/// </summary>
public sealed class PickUpAction : BaseAction
{
    public PickUpAction()
    {
        ActionName = "Pick Up";
        ActionCostCount = 1;
        Description = "Interact: take back an item you dropped.";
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
        var item = owner.RecoverDroppedItem(actor);
        owner.Events.Log(item == null ? $"{actor.Name} picks up 0 items" : $"{actor.Name} picks up {item.ItemName}",
            CombatLogSeverity.ActionHeader);
        return ActionExecutionResult.Completed;
    }
}

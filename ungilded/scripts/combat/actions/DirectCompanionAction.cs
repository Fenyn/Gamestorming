using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>A host-only command with no rules effect and no cost: hand the command menu to a
/// commanded creature, or back to its master. <see cref="GrantedActions"/> runs it.</summary>
internal sealed class DirectCompanionAction : BaseAction
{
    internal DirectCompanionAction(string name)
    {
        ActionId = "direct-companion";
        ActionName = name;
        ActionCostCount = 0;
        IsFreeAction = true;
    }

    public override bool CanPerform(ICharacter actor, ICharacter target = null!) => actor?.Health?.IsAlive == true;

    public override bool SupportsExplicitExecutionResults => true;
    public override void Execute(ICharacter actor, ICharacter target = null!) { }
    public override Task ExecuteAsync(ICharacter actor, ICharacter target = null!) => Task.CompletedTask;
    public override Task<ActionExecutionResult> ExecuteWithResultAsync(ICharacter actor, ICharacter target = null!)
        => Task.FromResult(CanPerform(actor) ? ActionExecutionResult.Completed : ActionExecutionResult.Rejected);
}

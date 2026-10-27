using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Spellcasting.Sustain;

namespace Ungilded.Combat;

/// <summary>Dismiss (1 action, concentrate) for a lasting spell that has no spell effect to end,
/// such as a summon. Core's <see cref="DismissSpellEffectAction"/> covers spell effects.</summary>
internal sealed class DismissActiveSpellAction : BaseAction
{
    private readonly ActiveSpell _spell;

    internal DismissActiveSpellAction(ActiveSpell spell)
    {
        _spell = spell;
        ActionId = "dismiss-spell";
        ActionName = $"Dismiss {spell.Action.ActionName}";
        ActionCostCount = 1;
        Traits = new TraitCollection(new[] { new TraitDefinition { TraitId = TraitIds.Concentrate, DisplayName = "Concentrate" } });
    }

    public override bool CanPerform(ICharacter actor, ICharacter target = null!)
        => !_spell.HasEnded && ReferenceEquals(actor, _spell.Caster) && base.CanPerform(actor, target);

    public override bool SupportsExplicitExecutionResults => true;
    public override void Execute(ICharacter actor, ICharacter target = null!) => Run(actor);
    public override Task ExecuteAsync(ICharacter actor, ICharacter target = null!) => Task.FromResult(Run(actor));
    public override Task<ActionExecutionResult> ExecuteWithResultAsync(ICharacter actor, ICharacter target = null!)
        => Task.FromResult(Run(actor));

    private ActionExecutionResult Run(ICharacter actor)
    {
        if (!CanPerform(actor)) return ActionExecutionResult.Rejected;
        var commitment = CommitCost(actor);
        if (commitment != ActionCommitResult.Committed)
            return commitment == ActionCommitResult.Disrupted ? ActionExecutionResult.Disrupted : ActionExecutionResult.Rejected;
        _spell.Dismiss();
        return ActionExecutionResult.Completed;
    }
}

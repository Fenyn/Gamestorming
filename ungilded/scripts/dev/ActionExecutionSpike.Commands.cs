using System.Linq;
using System.Threading.Tasks;
using Ungilded.Combat;
using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Contexts;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Compulsion;
using PF2e.Spellcasting.Effects;

namespace Ungilded.Dev;

/// <summary>The spell and compulsion commands: the slot rank picker reaches the cast, and a
/// compulsion blocks the actions it forbids and offers the ones it demands.</summary>
public partial class ActionExecutionSpike
{
    private const string RankSpellId = "rank-test";

    private async Task CheckSlotRankPicker()
    {
        using var arena = new Arena(4);
        var caster = arena.Actor;
        caster.Spellcasting = new PF2e.CharacterComponents.Spellcasting(caster, caster.Stats);
        var source = new SpellcastingSource { CastingType = SpellcastingType.Spontaneous, ProgressionFormula = SpellProgressionFormula.Explicit };
        source.ExplicitSlotsByRank[1] = 1;
        source.ExplicitSlotsByRank[2] = 2;
        caster.Spellcasting.Sources.Add(source);
        caster.Spellcasting.InitializeSlots();
        caster.Spellcasting.LeveledSpells.Add(new SpellCastAction
        {
            ActionName = "Rank test", SpellId = RankSpellId, ActionCostCount = 1, Traits = new TraitCollection(),
            TargetMode = TargetMode.Allies, Spell = new SpellDefinition { SpellLevel = 1 },
        });

        var entry = arena.Executor.GetSpellEntries(caster).FirstOrDefault(e => e.SpellId == RankSpellId);
        Check("Slot ranks: a spontaneous spell lists each castable slot rank",
            entry?.SlotRanks.Select(r => r.SlotRank).SequenceEqual(new[] { 1, 2 }) == true);
        Check("Slot ranks: each rank carries its slots left", entry?.SlotRanks.Select(r => r.SlotsLeft).SequenceEqual(new[] { 1, 2 }) == true);

        var controller = new PlayerTurnController(arena.Executor) { AutoEndTurn = false };
        controller.BeginTurn(caster);
        controller.BeginSpell(RankSpellId, -1, 2);
        controller.TileClicked(caster.GridPosition);
        for (int frame = 0; frame < 300 && controller.Busy; frame++) await Task.Delay(10);
        Check("Slot ranks: the picked rank reaches the cast", caster.Spellcasting.GetCurrentSlots(2) == 1
            && caster.Spellcasting.GetCurrentSlots(1) == 1 && caster.Actions.TotalActionsRemaining == 2);
        Check("Slot ranks: the cast clears the request on the preparation",
            caster.Spellcasting.LeveledSpells.OfType<SpellCastAction>().All(s => s.RequestedSlotRank == null));
        controller.EndControl();
    }

    private async Task CheckCompulsionBlock()
    {
        using (var arena = new Arena(2))
        {
            var charm = new SpellEffectDefinition { Id = "spike-charm", Name = "Charm", Duration = SpellEffectDuration.Unlimited };
            charm.Grants.Add(CompulsionGrants.Charm(false));
            SpellEffects.Apply(charm, arena.Actor, arena.Target, 1, "charm");
            var state = ActionBarStateBuilder.Build(arena.Executor, arena.Actor);
            Check("Compulsion: Strike shows the Charm reason", !state.CanStrike
                && state.StrikeDisabledReason == $"Charmed by {arena.Target.Name}");
            Check("Compulsion: a barred Strike is rejected and spends nothing",
                await arena.Executor.ExecuteStrike(arena.Actor, arena.Target) == ActionExecutionResult.Rejected
                && arena.Actor.Actions.TotalActionsRemaining == 3);
        }

        using (var arena = new Arena(4))
        {
            var command = new SpellEffectDefinition { Id = "spike-command", Name = "Command", Duration = SpellEffectDuration.Unlimited };
            command.Grants.Add(CompulsionGrants.Compel("Command",
                _ => new CompulsionEntry { Kind = CompulsionKind.Command, Name = "Command", Order = CommandOrder.DropProne }));
            SpellEffects.Apply(command, arena.Actor, arena.Target, 1, "command");
            arena.Actor.RuleEvents.Publish(new TurnStartedContext { Character = arena.Actor });

            ActionBarState? state = null;
            var controller = new PlayerTurnController(arena.Executor) { AutoEndTurn = false };
            controller.ButtonStateChanged += s => state = s;
            controller.BeginTurn(arena.Actor);
            Check("Compulsion: Move shows the Command reason", state is { CanMove: false, MoveDisabledReason: "Command: drop prone" });
            Check("Compulsion: Delay is closed while compelled", state is { CanDelay: false });
            Check("Compulsion: a forbidden Stride is rejected and spends nothing",
                await arena.Executor.ExecuteStride(arena.Actor, new PF2e.Vector2Int(2, 1)) == ActionExecutionResult.Rejected
                && arena.Actor.Actions.TotalActionsRemaining == 3);
            var drop = state?.SkillEntries.FirstOrDefault(e => e.Name == "Drop Prone");
            Check("Compulsion: the order is offered as a pinned command", drop is { Castable: true, Pinned: true });
            if (drop != null)
                Check("Compulsion: obeying spends an action and drops the hero prone",
                    await arena.Executor.ExecuteGrantedAction(arena.Actor, drop.ActionId, null) == ActionExecutionResult.Completed
                    && arena.Actor.Conditions.HasCondition(Condition.Prone) && arena.Actor.Actions.TotalActionsRemaining == 2);
            Check("Compulsion: an obeyed order frees the hero", CompulsionRules.Restriction(arena.Actor, new StrideAction()) == null);
            controller.EndControl();
        }
    }
}

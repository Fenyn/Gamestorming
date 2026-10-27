using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Spellcasting;
using Ungilded.Combat;
using Ungilded.Content;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class SpellIsolationSpike
{
    private async Task CheckHostRequestIsolation()
    {
        var grid = BattleGrid.CreateFlat(8, 8);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        var caster = PrologueCast.BuildFriend();
        var first = PrologueCast.BuildPlayer();
        var second = PrologueCast.BuildFriend();
        var characters = new[] { caster, first, second };
        for (int i = 0; i < characters.Length; i++)
        {
            grid.PlaceCreature(characters[i], new PF2eVec(i + 1, 1));
            scope.Registry.Register(characters[i]);
        }
        caster.Actions.RefillActions();
        var definition = new SpellCastAction
        {
            SpellId = "host-request-isolation", ActionName = "Request isolation", ActionCostCount = 1,
            TargetMode = TargetMode.Allies, CanTargetSelf = true,
            Area = new AreaDefinition { RangeInFeet = 60 },
            Spell = new SpellDefinition
            {
                SpellLevel = 0,
                CostVariants = new List<SpellCostVariant>
                {
                    new() { ActionCost = 2, RangeInFeet = 60, MaxTargets = 2, TargetMode = TargetMode.Allies, CanTargetSelf = true },
                    new() { ActionCost = 1, RangeInFeet = 5, MaxTargets = 1, TargetMode = TargetMode.Allies, CanTargetSelf = true },
                },
            },
        };
        var runner = new BattleRunner();
        var release = new TaskCompletionSource();
        bool firstPresentation = true;
        runner.SetPresenter(evt =>
        {
            if (evt.Type != BattleEventType.SpellCast || !firstPresentation) return Task.CompletedTask;
            firstPresentation = false;
            return release.Task;
        });
        var spells = new SpellActions(grid, new BattleEventEmitter(runner), _ => definition);
        var selected = new List<ICharacter> { first, second };
        var resolved = new List<SpellContext>();
        void Capture(SpellCompletionEvent evt)
        {
            if (evt.Caster == caster && evt.Context.SourceAction.SpellId == definition.SpellId)
                resolved.Add(evt.Context);
        }
        SpellCastAction.OnSpellResolved += Capture;
        try
        {
            var outer = spells.ExecuteCast(caster, definition.SpellId, 0, first.GridPosition, selected);
            Check("host outer request suspends before commitment", !outer.IsCompleted && caster.Actions.TotalActionsRemaining == 3);
            selected.Clear();
            definition.Spell.CostVariants[0].ActionCost = 3;
            definition.Spell.CostVariants[0].RangeInFeet = 0;
            var inner = await spells.ExecuteCast(caster, definition.SpellId, 1, caster.GridPosition);
            Check("nested host cast completes independently", inner == ActionExecutionResult.Completed && caster.Actions.TotalActionsRemaining == 2);
            Check("nested host cast leaves canonical staging clear", definition.ActiveVariant == null && definition.RuntimeRangeOverride == null);
            release.SetResult();
            Check("suspended host cast retains its original cost", await outer == ActionExecutionResult.Completed && caster.Actions.TotalActionsRemaining == 0);
            Check("host casts resolve with separate execution identities", resolved.Count == 2
                && !ReferenceEquals(resolved[0].SourceAction, resolved[1].SourceAction)
                && resolved.All(ctx => ReferenceEquals(ctx.SourceAction.PreparationIdentity, definition)));
            Check("host selected targets survive caller list changes", resolved.Count == 2
                && resolved[1].Targets.SequenceEqual(new ICharacter[] { first, second }));
            Check("host pending variant survives source option changes", resolved.Count == 2
                && resolved[1].ActiveVariant.ActionCost == 2 && resolved[1].ActiveVariant.RangeInFeet == 60);
        }
        finally
        {
            release.TrySetResult();
            SpellCastAction.OnSpellResolved -= Capture;
        }
    }
}

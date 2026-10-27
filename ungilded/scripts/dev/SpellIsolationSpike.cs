using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Ungilded.Autoload;
using Ungilded.Combat;
using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Spellcasting;

namespace Ungilded.Dev;

/// <summary>Cancellation before a spell resolves must leave its shared preparation untouched.</summary>
public partial class SpellIsolationSpike : SpikeBase
{
    protected override async Task RunSpikeAsync(DataManager data)
    {
        // The cast runs in an encounter runtime of its own with no board services.
        using var runtime = new EncounterRuntime();
        using var entered = runtime.Enter();
        var modifiers = new ModifierStack();
        var stats = new PF2eCharacterStats(modifiers) { Level = 1 };
        var caster = new PF2eCharacter
        {
            Name = "Caster", TeamId = 1, Stats = stats, StatProvider = stats,
            Actions = new ActionResource(), Combat = new CombatState(), Modifiers = modifiers,
        };
        caster.Actions.RefillActions();
        caster.Spellcasting = new PF2e.CharacterComponents.Spellcasting(caster, stats);
        var definition = new SpellCastAction
        {
            ActionName = "Isolation spell", SpellId = "isolation-spell", ActionCostCount = 1,
            Traits = new TraitCollection(), TargetMode = TargetMode.Allies,
            Area = new AreaDefinition { RangeInFeet = 30 },
            Spell = new SpellDefinition
            {
                SpellLevel = 0,
                CostVariants = new List<SpellCostVariant>
                {
                    new() { ActionCost = 2, RangeInFeet = 60, TargetMode = TargetMode.Allies },
                },
            },
        };
        caster.Spellcasting.Cantrips.Add(definition);
        var grid = BattleGrid.CreateFlat(4, 4);
        grid.PlaceCreature(caster, new PF2e.Vector2Int(1, 1));
        var runner = new BattleRunner(runtime);
        var release = new TaskCompletionSource();
        runner.SetPresenter(async evt =>
        {
            if (evt.Type != BattleEventType.SpellCast) return;
            await release.Task;
            throw new OperationCanceledException();
        });
        var spells = new SpellActions(grid, new BattleEventEmitter(runner), _ => definition);
        var pending = spells.ExecuteCast(caster, definition.SpellId, 0, caster.GridPosition);
        Check("presenter suspends before cost commitment", !pending.IsCompleted && caster.Actions.TotalActionsRemaining == 3);
        Check("suspended cast does not mutate the preparation", definition.ActiveVariant == null && definition.RuntimeRangeOverride == null);
        release.SetResult();
        bool cancelled = false;
        try { await pending; }
        catch (OperationCanceledException) { cancelled = true; }
        Check("presenter cancellation propagates", cancelled);
        Check("cancelled cast leaves no variant or range override", definition.ActiveVariant == null && definition.RuntimeRangeOverride == null);
        Check("cancelled presentation spends no actions", caster.Actions.TotalActionsRemaining == 3);

        runner.SetPresenter(_ => Task.CompletedTask);
        SpellContext? result = null;
        void Capture(SpellCompletionEvent evt) { if (evt.Caster == caster) result = evt.Context; }
        SpellCastAction.OnSpellResolved += Capture;
        try
        {
            Check("cast after cancellation completes", await spells.ExecuteCast(caster, definition.SpellId, 0, caster.GridPosition)
                == ActionExecutionResult.Completed);
        }
        finally { SpellCastAction.OnSpellResolved -= Capture; }
        Check("retry pays exactly its own variant cost", caster.Actions.TotalActionsRemaining == 1);
        Check("resolved cast has a separate execution action", result != null && !ReferenceEquals(result.SourceAction, definition));
        Check("retry leaves the preparation unchanged", definition.ActiveVariant == null && definition.RuntimeRangeOverride == null);

        var barrage = PF2e.Spellcasting.Catalog.SpellCatalog.Create("force-barrage");
        var barrageExecution = barrage.CreateExecution(barrage.Spell.CostVariants[2]);
        Check("Core subclass execution retains its action type", barrage.GetType() != typeof(SpellCastAction)
            && barrageExecution.GetType() == barrage.GetType() && !ReferenceEquals(barrageExecution, barrage));
        Check("Core subclass execution leaves its definition without a variant", barrage.ActiveVariant == null
            && barrage.RuntimeRangeOverride == null && ReferenceEquals(barrageExecution.Spell, barrage.Spell));
        await CheckHostRequestIsolation();
    }
}

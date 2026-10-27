using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Grid;
using Ungilded.Combat;
using Ungilded.Data;

namespace Ungilded.Dev;

public partial class SpellOutcomeSpike
{
    private async Task CheckClericDamageBatch(BattleGrid grid)
    {
        foreach (string id in new[] { "admonishing-ray", "bone-spray", "agonizing-despair" })
        {
            var caster = Caster(); var target = Caster(); target.TeamId = 2;
            var original = PresetSpells.Get(id)!;
            var spell = PresetSpells.AtRank(original, 3);
            caster.Spellcasting.LeveledSpells.Add(spell);
            grid.PlaceCreature(caster, new(1, 1)); grid.PlaceCreature(target, new(2, 1));
            _runtime.World.Registry.Register(caster); _runtime.World.Registry.Register(target);
            var runner = new BattleRunner(); runner.SetPresenter(_ => Task.CompletedTask);
            var spells = new SpellActions(grid, new BattleEventEmitter(runner), key => key == spell.SpellId ? spell : null);
            try
            {
                if (id == "admonishing-ray") target.Health.OverrideMaxHP(1);
                _runtime.Random.EnqueueD20(id == "admonishing-ray" ? 20 : 1);
                _runtime.Random.EnqueueDie(3, 3, 3, 3, 3, 3);
                Check($"{id} executes through the hosted spell command", await spells.ExecuteCast(caster, spell.SpellId, -1, target.GridPosition)
                    == ActionExecutionResult.Completed && caster.Actions.TotalActionsRemaining == 1);
                if (id == "admonishing-ray")
                    Check("Hosted Admonishing Ray knocks out instead of killing", target.Health.CurrentHP == 0 && !target.Health.IsDead
                        && target.Conditions.HasCondition(Condition.Unconscious));
                else if (id == "bone-spray")
                    Check("Hosted rank-three Bone Spray applies four persistent bleed on a critical failure", target.Conditions.GetAllConditions()
                        .Any(condition => condition.PersistentDamage is { DamageType: DamageType.Bleed } bleed && bleed.DamageDice.Modifier == 4));
                else Check("Hosted Agonizing Despair applies frightened three on a critical failure", target.Conditions.GetConditionValue(Condition.Frightened) == 3);
                Check($"{id} keeps its canonical rank after a heightened preparation", original.Spell.SpellLevel == (id == "admonishing-ray" ? 1 : id == "bone-spray" ? 2 : 3));
            }
            finally
            {
                _runtime.Random.ClearAllOverrides();
                grid.RemoveCreature(caster); grid.RemoveCreature(target);
                _runtime.World.Registry.Unregister(caster); _runtime.World.Registry.Unregister(target);
            }
        }
    }
}

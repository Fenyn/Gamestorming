using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Equipment;
using PF2e.RuleEvents;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Catalog.Spells.Domains;
using PF2e.Spellcasting.Effects;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Data;

namespace Ungilded.Dev;

public partial class SpellOutcomeSpike
{
    private async Task CheckDomainSpells(BattleGrid grid)
    {
        var caster = Caster(); caster.Stats.Level = 6;
        caster.Stats.CharacterClass.ClassName = "Cleric";
        caster.Spellcasting.Sources[0].Tradition = SpellcastingTradition.Divine;
        caster.BuildChoices = new() { Deity = PresetDeities.Aveline };
        caster.Appendages = new AppendageTracker();
        var symbol = new ItemInstance(new MiscItemDefinition { ItemId = "religious-symbol-wooden", ItemName = "Religious symbol" });
        ReligiousSymbolRules.Bind(symbol, caster.BuildChoices.Deity.DefinitionId);
        caster.Appendages.SetOffHand(symbol);
        var target = Caster(); target.TeamId = 2; var ally = Caster();
        grid.PlaceCreature(caster, new(0, 2)); grid.PlaceCreature(target, new(4, 2)); grid.PlaceCreature(ally, new(1, 2));
        foreach (var actor in new[] { caster, target, ally }) _runtime.World.Registry.Register(actor);
        caster.Spellcasting.IncrementMaxFocusPoints(3);
        var flash = DomainSpells.DazzlingFlash(); var blessing = DomainSpells.HealersBlessing(); var truth = DomainSpells.WordOfTruth();
        caster.Spellcasting.LeveledSpells.AddRange(new SpellAction[] { flash, blessing, truth });
        var runner = new BattleRunner(); runner.SetPresenter(_ => Task.CompletedTask);
        var spells = new SpellActions(grid, new BattleEventEmitter(runner), id => caster.Spellcasting.LeveledSpells.OfType<SpellCastAction>().FirstOrDefault(s => s.SpellId == id));
        try
        {
            Check("Rank-three Dazzling Flash preview reaches a target beyond the original cone", spells.GetAreaTemplateTiles(caster, flash.SpellId, target.GridPosition).Contains(target.GridPosition)
                && flash.Area.SizeInFeet == 15);
            _runtime.Random.EnqueueD20(1, 1, 1);
            Check("Hosted Dazzling Flash uses its heightened cone and spends a focus point", await spells.ExecuteCast(caster, flash.SpellId, -1, target.GridPosition) == ActionExecutionResult.Completed
                && target.Conditions.HasCondition(Condition.Blinded) && caster.Spellcasting.CurrentFocusPoints == 2);
            caster.Actions.RefillActions();
            Check("Hosted Healer's Blessing applies a native lasting effect", await spells.ExecuteCast(caster, blessing.SpellId, -1, ally.GridPosition) == ActionExecutionResult.Completed
                && SpellEffects.On(ally).Any(effect => effect.Definition.Id.StartsWith("healers-blessing:")));
            Check("Hosted Word of Truth uses its isolated subclass and grants the Diplomacy bonus", await spells.ExecuteCast(caster, truth.SpellId, -1, caster.GridPosition) == ActionExecutionResult.Completed
                && caster.Modifiers.GetModifierTotal(StatType.Diplomacy) == 2 && caster.Spellcasting.CurrentFocusPoints == 0);
        }
        finally
        {
            _runtime.Random.ClearAllOverrides();
            foreach (var actor in new[] { caster, target, ally })
            {
                foreach (var effect in SpellEffects.On(actor)) SpellEffects.End(effect);
                grid.RemoveCreature(actor); _runtime.World.Registry.Unregister(actor);
            }
        }
    }
}

using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using PF2e.Utilities;
using Ungilded.Combat;

namespace Ungilded.Dev;

public partial class SpellOutcomeSpike
{
    private async Task CheckClericChannelBatch(BattleGrid grid)
    {
        var caster = Caster(); caster.Stats.Level = 6;
        caster.Features = new FeatureHolder(); caster.Features.Initialize(caster);
        var east = Caster(); var west = Caster(); var ally = Caster();
        east.TeamId = west.TeamId = 2; east.Health.HasVoidHealing = west.Health.HasVoidHealing = true;
        var actors = new[] { caster, east, west, ally };
        grid.PlaceCreature(caster, new(2, 2)); grid.PlaceCreature(east, new(3, 2));
        grid.PlaceCreature(west, new(1, 2)); grid.PlaceCreature(ally, new(4, 2));
        foreach (var actor in actors) _runtime.World.Registry.Register(actor);
        foreach (var target in new[] { east, west }) target.Modifiers.AddModifier(new ConditionModifier
            { SourceInstanceId = System.Guid.NewGuid(), TargetStat = StatType.Fortitude, Type = ModifierType.Untyped, Value = -20 });
        var heal = DivineSpellCatalog.Heal(); caster.Spellcasting.LeveledSpells.Add(heal);
        caster.Spellcasting.DivineFont = new DivineFontPool(); caster.Spellcasting.DivineFont.Configure(DivineSpellCatalog.HealIdentity, 6, 1);
        var runner = new BattleRunner(); runner.SetPresenter(_ => Task.CompletedTask);
        var emitter = new BattleEventEmitter(runner);
        var spells = new SpellActions(grid, emitter, id => id == heal.SpellId ? heal : null);
        var skills = new SkillActions(grid, emitter, new MovementActions(grid, emitter));
        try
        {
            caster.Features.GrantFeature(ClericFeatCatalog.Create("cast-down"));
            Check("Cast Down appears as a native granted action", caster.Features.ActiveFeatures.SelectMany(feature => feature.GrantedActions)
                .Single(action => action.ActionId == "cast-down") is CastDownAction);
            int speed = StatsCalculator.GetEffectiveSpeed(east);
            Check("The combat menu offers Cast Down only to its owner", skills.GetSkillEntries(caster).Any(entry => entry.ActionId == "cast-down")
                && skills.GetSkillEntries(ally).All(entry => entry.ActionId != "cast-down"));
            Check("The hosted Cast Down command arms its spellshape", await skills.ExecuteSelfSkill(caster, "cast-down") == ActionExecutionResult.Completed
                && SpellshapeRules.IsPending(caster, "cast-down"));
            _runtime.Random.EnqueueD20(1); _runtime.Random.EnqueueDie(4);
            Check("Hosted Cast Down applies prone and the critical Speed penalty", await spells.ExecuteCast(caster, heal.SpellId, 0, east.GridPosition)
                == ActionExecutionResult.Completed && east.Conditions.HasCondition(Condition.Prone)
                && StatsCalculator.GetEffectiveSpeed(east) == speed - 10 && caster.Actions.TotalActionsRemaining == 1);

            caster.Actions.RefillActions(); caster.Features.GrantFeature(ClericFeatCatalog.Create("directed-channel"));
            var entries = spells.GetSpellEntries(caster).Where(entry => entry.SpellId == heal.SpellId).ToArray();
            Check("Directed Channel offers the emanation and a separate cone", entries.Length == 4 && entries[2].Name.Contains("Emanation")
                && entries[3].Name.Contains("Directed cone") && entries[3].ActionCost == 3 && entries[3].Targeting == TargetingKind.AreaAim);
            var tiles = spells.GetAreaTemplateTiles(caster, heal.SpellId, east.GridPosition, 3);
            Check("Directed cone preview follows the chosen direction", tiles.Contains(east.GridPosition) && !tiles.Contains(west.GridPosition));
            int westHP = west.Health.CurrentHP, eastHP = east.Health.CurrentHP;
            ally.Health.SetCurrentHP(70); caster.Health.SetCurrentHP(70);
            int font = caster.Spellcasting.DivineFont.CurrentSlots;
            _runtime.Random.EnqueueD20(1); _runtime.Random.EnqueueDie(4, 4);
            Check("Directed Heal damages undead, heals living creatures, and spends one font casting", await spells.ExecuteCast(caster, heal.SpellId, 3, east.GridPosition)
                == ActionExecutionResult.Completed && east.Health.CurrentHP < eastHP && west.Health.CurrentHP == westHP
                && ally.Health.CurrentHP > 70 && caster.Health.CurrentHP == 70 && caster.Actions.TotalActionsRemaining == 0
                && caster.Spellcasting.DivineFont.CurrentSlots == font - 1);
            caster.Actions.RefillActions();
            var directed = caster.Features.ActiveFeatures.OfType<DirectedChannelFeature>().Single();
            runner.SetPresenter(_ => { caster.Features.RevokeFeature(directed); return Task.CompletedTask; });
            font = caster.Spellcasting.DivineFont.CurrentSlots;
            Check("Revoking Directed Channel while presenting rejects without spending", await spells.ExecuteCast(caster, heal.SpellId, 3, east.GridPosition)
                == ActionExecutionResult.Rejected && caster.Actions.TotalActionsRemaining == 3 && caster.Spellcasting.DivineFont.CurrentSlots == font);
            Check("A stale cone index cannot fall back to a touch cast", await spells.ExecuteCast(caster, heal.SpellId, 3, east.GridPosition)
                == ActionExecutionResult.Rejected && caster.Actions.TotalActionsRemaining == 3);
        }
        finally
        {
            caster.Features.RevokeAll(); _runtime.Random.ClearAllOverrides();
            foreach (var actor in actors) { grid.RemoveCreature(actor); _runtime.World.Registry.Unregister(actor); }
        }
    }
}

using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Effects;
using Ungilded.Combat;

namespace Ungilded.Dev;

public partial class SpellOutcomeSpike
{
    private async Task CheckClericInfusionBatch(BattleGrid grid)
    {
        var caster = Caster(); caster.Stats.Level = 6; caster.Features = new FeatureHolder(); caster.Features.Initialize(caster);
        caster.Features.GrantFeature(ClericFeatCatalog.Create("divine-infusion")); caster.Features.GrantFeature(ClericFeatCatalog.Create("selective-energy"));
        var ally = Caster(); ally.Health.SetCurrentHP(70);
        var enemy = Caster(); enemy.TeamId = 2; enemy.Health.SetCurrentHP(70);
        var undead = Caster(); undead.TeamId = 2; undead.Health.HasVoidHealing = true;
        var actors = new[] { caster, ally, enemy, undead };
        grid.PlaceCreature(caster, new(2, 2)); grid.PlaceCreature(ally, new(3, 2)); grid.PlaceCreature(enemy, new(2, 3)); grid.PlaceCreature(undead, new(1, 2));
        foreach (var actor in actors) _runtime.World.Registry.Register(actor);
        var heal = DivineSpellCatalog.Heal(); caster.Spellcasting.LeveledSpells.Add(heal);
        caster.Spellcasting.DivineFont = new DivineFontPool(); caster.Spellcasting.DivineFont.Configure(DivineSpellCatalog.HealIdentity, 6, 1);
        var runner = new BattleRunner(_runtime); runner.SetPresenter(_ => Task.CompletedTask);
        var emitter = new BattleEventEmitter(runner); var spells = new SpellActions(grid, emitter, id => id == heal.SpellId ? heal : null);
        var skills = new SkillActions(grid, emitter, new MovementActions(grid, emitter));
        Task<System.Collections.Generic.IReadOnlyList<ICharacter>> Exclude(CreatureSubsetChoice choice)
            => Task.FromResult<System.Collections.Generic.IReadOnlyList<ICharacter>>(new[] { enemy });
        try
        {
            Check("The combat menu offers Divine Infusion", skills.GetSkillEntries(caster).Any(entry => entry.ActionId == "divine-infusion"));
            Check("The hosted Divine Infusion command arms a spellshape", await skills.ExecuteSelfSkill(caster, "divine-infusion") == ActionExecutionResult.Completed
                && SpellshapeRules.IsPending(caster, "divine-infusion"));
            _runtime.Random.EnqueueDie(3);
            Check("Hosted healing infuses its recipient through the shared spell pipeline", await spells.ExecuteCast(caster, heal.SpellId, 0, ally.GridPosition)
                == ActionExecutionResult.Completed && ally.Health.CurrentHP == 73 && SpellEffects.Has(ally, "divine-infusion-vitality")
                && caster.Actions.TotalActionsRemaining == 1);
            caster.Actions.RefillActions(); _runtime.Choices.CreatureSubsetRequested += Exclude;
            _runtime.Random.EnqueueD20(1); _runtime.Random.EnqueueDie(4);
            int undeadHP = undead.Health.CurrentHP, font = caster.Spellcasting.DivineFont.CurrentSlots;
            Check("Hosted Selective Energy excludes a chosen living foe from healing", await spells.ExecuteCast(caster, heal.SpellId, 2, null)
                == ActionExecutionResult.Completed && enemy.Health.CurrentHP == 70 && ally.Health.CurrentHP > 73 && undead.Health.CurrentHP < undeadHP
                && caster.Spellcasting.DivineFont.CurrentSlots == font - 1 && caster.Actions.TotalActionsRemaining == 0);
        }
        finally
        {
            _runtime.Choices.CreatureSubsetRequested -= Exclude; caster.Features.RevokeAll(); _runtime.Random.ClearAllOverrides();
            foreach (var actor in actors) { grid.RemoveCreature(actor); _runtime.World.Registry.Unregister(actor); }
        }
    }
}

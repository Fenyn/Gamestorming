using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Classes;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Grid;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Catalog.Spells.Domains;
using Ungilded.Combat;

namespace Ungilded.Dev;

public partial class SpellOutcomeSpike
{
    private async Task CheckClericLevelTwo(BattleGrid grid)
    {
        var caster = Caster(); caster.Stats.Level = 6;
        var undead = Caster(); undead.TeamId = 2; undead.Health.HasVoidHealing = true;
        undead.Stats.Ancestry = new AncestryDefinition { Traits = new TraitCollection(new[] { new TraitDefinition { TraitId = "undead" } }) };
        var living = Caster(); living.TeamId = 2; var ally = Caster();
        var actors = new[] { caster, undead, living, ally };
        foreach (var actor in actors) _runtime.World.Registry.Register(actor);
        grid.PlaceCreature(caster, new(0, 2)); grid.PlaceCreature(undead, new(1, 2));
        grid.PlaceCreature(living, new(1, 3)); grid.PlaceCreature(ally, new(4, 2));
        caster.Health.SetCurrentHP(70); caster.Features = new FeatureHolder(); caster.Features.Initialize(caster);
        caster.Features.GrantFeature(new SapLifeFeature()); caster.Features.GrantFeature(new PanicTheDeadFeature());
        caster.Spellcasting.DivineFont = new DivineFontPool(); caster.Spellcasting.DivineFont.Configure(DivineSpellCatalog.HealIdentity, 6, 3);
        var heal = DivineSpellCatalog.Heal(); var harm = DivineSpellCatalog.Harm(); var flash = DomainSpells.DazzlingFlash();
        caster.Spellcasting.LeveledSpells.AddRange(new SpellAction[] { heal, harm, flash });
        caster.Spellcasting.IncrementMaxFocusPoints(1);
        var runner = new BattleRunner(); runner.SetPresenter(_ => Task.CompletedTask);
        var spells = new SpellActions(grid, new BattleEventEmitter(runner), id => caster.Spellcasting.LeveledSpells.OfType<SpellCastAction>().FirstOrDefault(s => s.SpellId == id));
        Task<PF2e.Vector2Int?> Pick(ICharacter actor, ICharacter target, System.Collections.Generic.IReadOnlyList<PF2e.Vector2Int> choices)
            => Task.FromResult<PF2e.Vector2Int?>(choices.Contains(new(3, 2)) ? new(3, 2) : null);
        try
        {
            _runtime.Random.EnqueueD20(1); _runtime.Random.EnqueueDie(2, 2, 2);
            Check("Hosted Heal triggers Panic the Dead against an undead foe", await spells.ExecuteCast(caster, heal.SpellId, 0, undead.GridPosition) == ActionExecutionResult.Completed
                && undead.Conditions.HasCondition(Condition.Frightened) && undead.Conditions.HasCondition(Condition.Fleeing));
            caster.Actions.RefillActions(); caster.Spellcasting.DivineFont.Configure(DivineSpellCatalog.HarmIdentity, 6, 3);
            int hp = caster.Health.CurrentHP; _runtime.Random.EnqueueD20(1); _runtime.Random.EnqueueDie(2, 2, 2);
            Check("Hosted Harm restores the consumed rank through Sap Life", await spells.ExecuteCast(caster, harm.SpellId, 1, living.GridPosition) == ActionExecutionResult.Completed
                && caster.Health.CurrentHP == hp + 3);
            caster.Actions.RefillActions(); caster.Features.GrantFeature(ClericFeatCatalog.Create("widen-spell"));
            await caster.Features.ActiveFeatures.SelectMany(feature => feature.GrantedActions).OfType<WidenSpellAction>().Single().ExecuteWithResultAsync(caster);
            Check("Hosted spell previews compose Widen with rank-three domain heightening", SpellshapeRules.GetEffectiveArea(caster, flash).SizeInFeet == 40
                && spells.GetAreaTemplateTiles(caster, flash.SpellId, ally.GridPosition).Contains(ally.GridPosition));
            caster.Features.GrantFeature(new RapidResponseFeature()); _runtime.Choices.DestinationRequested += Pick;
            int actions = caster.Actions.TotalActionsRemaining;
            await _runtime.Reactions.DeliverDamage(living, ally, new DamageResult { TotalDamage = ally.Health.CurrentHP, Source = living });
            Check("A hosted ally defeat awaits Rapid Response movement and spends only the reaction", caster.GridPosition == new PF2e.Vector2Int(3, 2)
                && !caster.Actions.ReactionAvailable && caster.Actions.TotalActionsRemaining == actions);
        }
        finally
        {
            _runtime.Choices.DestinationRequested -= Pick; caster.Features.RevokeAll(); _runtime.Random.ClearAllOverrides();
            foreach (var actor in actors) { grid.RemoveCreature(actor); _runtime.World.Registry.Unregister(actor); }
        }
    }
}

using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.TurnManagement;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SpellOutcomeSpike
{
    private async Task CheckClericRestorativeBatch(BattleGrid grid)
    {
        var build = new FreeplayBuild { HeroId = "tharr", Picks = [new(1, FreeplayOptions.Class, "healing-hands"),
            new(4, FreeplayOptions.Class, "restorative-strike"), new(6, FreeplayOptions.Class, "divine-weapon")] };
        var hero = PresetCharacters.BuildFreeplay(build, 6); hero.Health.SetCurrentHP(10);
        var enemy = Caster(); enemy.TeamId = 2; enemy.Health.OverrideMaxHP(1000); enemy.Health.SetCurrentHP(1000);
        var ally = Caster(); ally.Health.SetCurrentHP(10);
        grid.PlaceCreature(hero, new(1, 2)); grid.PlaceCreature(enemy, new(2, 2)); grid.PlaceCreature(ally, new(3, 2));
        foreach (var actor in new[] { hero, enemy, ally }) _runtime.World.Registry.Register(actor);
        var previousTurns = _runtime.World.Turns; var turns = new TurnManager(_runtime, _runtime.World.Registry); _runtime.World.Turns = turns;
        var events = new List<BattleEvent>(); var runner = new BattleRunner(_runtime);
        runner.SetPresenter(evt => { events.Add(evt); return Task.CompletedTask; });
        var emitter = new BattleEventEmitter(runner); var skills = new SkillActions(grid, emitter, new MovementActions(grid, emitter));
        int offers = 0;
        Task<bool> Offer(ICharacter actor, ICharacter target, string name, string description)
        { if (name == "Divine Weapon") offers++; return Task.FromResult(true); }
        Task<ICharacter> Recipient(ICharacter actor, IReadOnlyList<ICharacter> choices) => Task.FromResult<ICharacter>(ally);
        _runtime.Choices.EffectRequested += Offer; _runtime.Choices.TargetRequested += Recipient;
        try
        {
            turns.StartEncounterWithFixedOrder(new() { hero, enemy, ally }); int slots = hero.Spellcasting.DivineFont.CurrentSlots;
            _runtime.Random.EnqueueD20(20); _runtime.Random.EnqueueDie(3, 3, 3, 2, 2, 2);
            Check("The combat menu offers Restorative Strike and its melee target", skills.GetSkillEntries(hero).Any(entry => entry.ActionId == "restorative-strike")
                && skills.GetSkillTargets(hero, "restorative-strike").Tiles.Contains(enemy.GridPosition));
            Check("Hosted Restorative Strike heals both recipients using one slot and two actions", await skills.ExecuteSkillAction(hero, "restorative-strike", enemy.GridPosition)
                == ActionExecutionResult.Completed && hero.Health.CurrentHP == 19 && ally.Health.CurrentHP == 19
                && hero.Actions.TotalActionsRemaining == 1 && hero.Spellcasting.DivineFont.CurrentSlots == slots - 1);
            var action = hero.Features.GetAllGrantedActions().OfType<RestorativeStrikeAction>().Single();
            Check("Finishing the subordinate divine spell offers Divine Weapon before its Strike", offers == 1
                && action.ResolvedStrikes.Single().DamageResult.BonusDamageEntries.Any(entry => entry.Source == "Divine Weapon"));
            Check("The presenter receives both heals and only one Cast a Spell event", events.Count(evt => evt.Type == BattleEventType.SpellCast) == 1
                && events.Any(evt => evt.Type == BattleEventType.Healed && evt.Target == hero && evt.IntValue == 9)
                && events.Any(evt => evt.Type == BattleEventType.Healed && evt.Target == ally && evt.IntValue == 9));
            var cards = Ungilded.Data.ActionDetails.ForOption(FreeplayOptions.Find("restorative-strike"));
            Check("Restorative Strike details show its healing-only subordinate spell forms", cards[0].ActionCost == 2
                && cards.Where(card => card.Name is "Heal" or "Harm").All(card => card.ActionCost == 1
                    && card.Fields.Any(field => field.Label == "Healing") && !card.Traits.Contains("Manipulate", System.StringComparer.OrdinalIgnoreCase)));
            Check("Divine Weapon details identify its free action", Ungilded.Data.ActionDetails.ForOption(FreeplayOptions.Find("divine-weapon"))[0].Use
                == Ungilded.Data.ActionUseKind.FreeAction);
        }
        finally
        {
            _runtime.Choices.EffectRequested -= Offer; _runtime.Choices.TargetRequested -= Recipient;
            turns.EndEncounter(); _runtime.World.Turns = previousTurns; hero.Features.RevokeAll(); _runtime.Random.ClearAllOverrides();
            foreach (var actor in new[] { hero, enemy, ally }) { grid.RemoveCreature(actor); _runtime.World.Registry.Unregister(actor); }
        }
    }
}

using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.RuleEvents.Contexts;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Catalog;
using PF2e.TurnManagement;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SpellOutcomeSpike
{
    private async Task CheckClericSharedBatch(BattleGrid grid)
    {
        var build = new FreeplayBuild { HeroId = "tharr", Picks = [new(2, FreeplayOptions.Class, "resilient-mind"),
            new(4, FreeplayOptions.Class, "prayer-touched-weapon"), new(6, FreeplayOptions.Class, "detonating-spell")] };
        var hero = PresetCharacters.BuildFreeplay(build, 6); hero.Health.SetCurrentHP(10);
        var enemy = Caster(); enemy.TeamId = 2; enemy.Health.HasVoidHealing = true;
        var bystander = Caster(); bystander.TeamId = 2;
        foreach (var actor in new[] { enemy, bystander }) { actor.Health.OverrideMaxHP(1000); actor.Health.SetCurrentHP(1000); }
        grid.PlaceCreature(hero, new(1, 2)); grid.PlaceCreature(enemy, new(2, 2)); grid.PlaceCreature(bystander, new(3, 2));
        foreach (var actor in new[] { hero, enemy, bystander }) _runtime.World.Registry.Register(actor);
        var previousTurns = _runtime.World.Turns;
        var turns = new TurnManager(_runtime, _runtime.World.Registry); _runtime.World.Turns = turns;
        var events = new List<BattleEvent>(); var runner = new BattleRunner(_runtime);
        runner.SetPresenter(evt => { events.Add(evt); return Task.CompletedTask; });
        var lance = SpellCatalog.Create("divine-lance"); hero.Spellcasting.Cantrips.Add(lance);
        var executor = new PlayerActionExecutor(_runtime, runner, grid,
            id => id == "divine-lance" ? lance : id == "heal" ? DivineSpellCatalog.Heal() : null);
        int offers = 0;
        Task<bool> Offer(ICharacter actor, ICharacter target, string name, string description)
        { if (name == "Prayer-Touched Weapon") offers++; return Task.FromResult(true); }
        _runtime.Choices.EffectRequested += Offer;
        try
        {
            turns.StartEncounterWithFixedOrder(new() { hero, enemy, bystander });
            _runtime.Random.EnqueueDie(3, 3, 3);
            Check("Hosted divine font healing offers Prayer-Touched Weapon without spending another action",
                await executor.Spells.ExecuteCast(hero, "heal", 0, hero.GridPosition) == ActionExecutionResult.Completed
                && offers == 1 && hero.Actions.TotalActionsRemaining == 2);
            _runtime.Random.EnqueueD20(20); _runtime.Random.EnqueueDie(3, 3, 3, 3, 3);
            Check("Hosted Strikes apply Prayer-Touched Weapon vitality through the native damage resolver",
                await executor.ExecuteStrike(hero, enemy) == ActionExecutionResult.Completed
                && events.Any(evt => evt.Type == BattleEventType.DamageDealt && evt.Damage?.BonusDamageEntries
                    .Any(entry => entry.Source == "Prayer-Touched Weapon") == true));

            hero.Actions.RefillActions(); events.Clear(); _runtime.Random.ClearAllOverrides();
            Check("The Cleric combat command arms the shared Detonating Spell",
                await executor.Skills.ExecuteSkillAction(hero, "detonating-spell", hero.GridPosition) == ActionExecutionResult.Completed
                && hero.Actions.TotalActionsRemaining == 2);
            int hp = bystander.Health.CurrentHP;
            _runtime.Random.EnqueueD20(20); _runtime.Random.EnqueueDie(3, 3, 3, 3, 3, 3);
            Check("Hosted Detonating Spell delivers and presents rank-scaled splash once",
                await executor.Spells.ExecuteCast(hero, "divine-lance", -1, enemy.GridPosition) == ActionExecutionResult.Completed
                && hp - bystander.Health.CurrentHP == 3
                && events.Count(evt => evt.Type == BattleEventType.DamageDealt && evt.Target == bystander && evt.IntValue == 3) == 1
                && events.Any(evt => evt.Type == BattleEventType.DamageDealt && evt.Target == bystander && evt.Description.Contains("splash")));
            Check("The original spell target receives no splash result", events.Where(evt => evt.Type == BattleEventType.DamageDealt && evt.Target == enemy)
                .All(evt => !evt.Description.Contains("splash")));
        }
        finally
        {
            _runtime.Choices.EffectRequested -= Offer;
            turns.EndEncounter(); _runtime.World.Turns = previousTurns; hero.Features.RevokeAll(); _runtime.Random.ClearAllOverrides();
            foreach (var actor in new[] { hero, enemy, bystander }) { grid.RemoveCreature(actor); _runtime.World.Registry.Unregister(actor); }
        }
    }
}

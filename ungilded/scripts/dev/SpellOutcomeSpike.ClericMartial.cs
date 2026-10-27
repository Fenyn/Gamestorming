using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.RuleEvents.Contexts;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SpellOutcomeSpike
{
    private async Task CheckClericMartialBatch(BattleGrid grid)
    {
        var build = new FreeplayBuild { HeroId = "tharr", Emblazon = "shield", Picks = [new(2, FreeplayOptions.Class, "emblazon-armament"),
            new(4, FreeplayOptions.Class, "raise-symbol"), new(6, FreeplayOptions.Class, "channel-smite")] };
        var hero = PresetCharacters.BuildFreeplay(build, 6); var enemy = Caster(); enemy.TeamId = 2; enemy.Health.HasVoidHealing = true;
        grid.PlaceCreature(hero, new(2, 2)); grid.PlaceCreature(enemy, new(3, 2));
        _runtime.World.Registry.Register(hero); _runtime.World.Registry.Register(enemy);
        var events = new List<BattleEvent>(); var runner = new BattleRunner(_runtime);
        runner.SetPresenter(evt => { events.Add(evt); return Task.CompletedTask; });
        var emitter = new BattleEventEmitter(runner); var skills = new SkillActions(grid, emitter, new MovementActions(grid, emitter));
        try
        {
            Check("The combat menu offers the native Raise Symbol command", skills.GetSkillEntries(hero).Any(entry => entry.ActionId == "raise-symbol"));
            Check("Raise Symbol raises the emblazoned shield through the hosted command", await skills.ExecuteSelfSkill(hero, "raise-symbol") == ActionExecutionResult.Completed
                && hero.Equipment.IsShieldRaised && PF2e.Spellcasting.Effects.SpellEffects.Has(hero, "raise-symbol") && hero.Actions.TotalActionsRemaining == 2);
            var save = new SavingThrowContext { Saver = hero, SaveType = SavingThrow.Will }; hero.RuleEvents.Publish(save);
            Check("Hosted Raise Symbol grants the native save bonus", save.Modifiers.Total == 2);
            hero.Actions.RefillActions(); events.Clear(); int hp = enemy.Health.CurrentHP, slots = hero.Spellcasting.DivineFont.CurrentSlots;
            _runtime.Random.EnqueueD20(20); _runtime.Random.EnqueueDie(3, 3, 3, 3, 3, 3);
            Check("The combat menu offers Channel Smite and its legal melee target", skills.GetSkillEntries(hero).Any(entry => entry.ActionId == "channel-smite")
                && skills.GetSkillTargets(hero, "channel-smite").Tiles.Contains(enemy.GridPosition));
            Check("Hosted Channel Smite spends two actions and one font slot", await skills.ExecuteSkillAction(hero, "channel-smite", enemy.GridPosition)
                == ActionExecutionResult.Completed && hero.Actions.TotalActionsRemaining == 1 && hero.Spellcasting.DivineFont.CurrentSlots == slots - 1);
            var hits = events.Where(evt => evt.Type == BattleEventType.DamageDealt && evt.Target == enemy).ToArray();
            Check("The combat presenter receives separate Strike and divine spell damage without rerolling", hits.Length == 2
                && hits.Sum(evt => evt.IntValue) == hp - enemy.Health.CurrentHP && hits.Any(evt => evt.DamageType == DamageType.Vitality)
                && events.Any(evt => evt.Type == BattleEventType.SpellCast));
            var cards = Ungilded.Data.ActionDetails.ForOption(FreeplayOptions.Find("channel-smite"));
            Check("Channel Smite details show the automatic save and omit manipulate", cards.Where(card => card.Name is "Heal" or "Harm").All(card =>
                card.Fields.Any(field => field.Label == "Defense" && field.Value.Contains("Automatic failure"))
                && !card.Traits.Contains("Manipulate", System.StringComparer.OrdinalIgnoreCase)));
        }
        finally
        {
            hero.Features.RevokeAll(); _runtime.Random.ClearAllOverrides();
            grid.RemoveCreature(hero); grid.RemoveCreature(enemy); _runtime.World.Registry.Unregister(hero); _runtime.World.Registry.Unregister(enemy);
        }
    }
}

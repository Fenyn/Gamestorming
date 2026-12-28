using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Companions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Spellcasting;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SpellOutcomeSpike
{
    private async Task CheckClericFontBatch(BattleGrid grid)
    {
        var build = new FreeplayBuild { HeroId = "tharr", Deity = "thessora", Font = DivineFontType.Harm, HealingFontSlots = 1,
            LegacyEvilAligned = true, Picks = [new(2, FreeplayOptions.Class, "versatile-font"), new(4, FreeplayOptions.Class, "command-undead")] };
        var hero = PresetCharacters.BuildFreeplay(build, 6); var undead = Caster(); undead.TeamId = 2; undead.Stats.Level = 1;
        undead.Stats.Ancestry = new() { Traits = new(new[] { new TraitDefinition { TraitId = "undead" } }) };
        undead.Health.SetCurrentHP(10); hero.Health.SetCurrentHP(10);
        grid.PlaceCreature(hero, new(1, 2)); grid.PlaceCreature(undead, new(2, 2));
        _runtime.World.Registry.Register(hero); _runtime.World.Registry.Register(undead);
        var runner = new BattleRunner(_runtime); runner.SetPresenter(_ => Task.CompletedTask);
        var executor = new PlayerActionExecutor(_runtime, runner, grid,
            id => id == "heal" ? DivineSpellCatalog.Heal() : id == "harm" ? DivineSpellCatalog.Harm() : null);
        try
        {
            _runtime.Random.EnqueueDie(3, 3, 3);
            Check("A Cleric can spend its prepared Heal font without an ordinary preparation",
                await executor.Spells.ExecuteCast(hero, "heal", 0, hero.GridPosition) == ActionExecutionResult.Completed
                && hero.Spellcasting.DivineFont.GetRemainingFontSlots(DivineSpellCatalog.HealIdentity) == 0
                && hero.Spellcasting.DivineFont.GetRemainingFontSlots(DivineSpellCatalog.HarmIdentity) == 4);
            hero.Actions.RefillActions(); _runtime.Random.ClearAllOverrides();
            Check("The host exposes the one-action Command Undead spellshape",
                executor.Skills.GetSkillEntries(hero).Any(entry => entry.ActionId == "command-undead")
                && await executor.Skills.ExecuteSelfSkill(hero, "command-undead") == ActionExecutionResult.Completed);
            var forecast = ForecastBuilder.Spell(hero, undead, DivineSpellCatalog.Harm());
            Check("Command Undead forecasts Will and control without a Harm healing ghost", forecast.Action == "Command Undead"
                && forecast.Hp == null && forecast.Rolls.Single().Label.Contains("Will")
                && forecast.Result?.PerDegree?.Any(effect => effect?.Full.Contains("control", System.StringComparison.OrdinalIgnoreCase) == true) == true);
            _runtime.Random.EnqueueD20(1);
            Check("Hosted Command Undead spends Harm and creates native minion control instead of healing",
                await executor.Spells.ExecuteCast(hero, "harm", 0, undead.GridPosition) == ActionExecutionResult.Completed
                && CompanionRules.For(undead)?.Master == hero && undead.TeamId == hero.TeamId && undead.Health.CurrentHP == 10
                && hero.Actions.TotalActionsRemaining == 1 && hero.Spellcasting.DivineFont.GetRemainingFontSlots(DivineSpellCatalog.HarmIdentity) == 3);
        }
        finally
        {
            CompanionRules.For(undead)?.Dispose(); hero.Features.RevokeAll(); _runtime.Random.ClearAllOverrides();
            foreach (var actor in new[] { hero, undead }) { grid.RemoveCreature(actor); _runtime.World.Registry.Unregister(actor); }
        }
    }
}

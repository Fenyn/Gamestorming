using System.Linq;
using System.Text.Json;
using PF2e.Actions;
using PF2e.RuleEvents.Features;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckClericChannelAccess()
    {
        foreach (var (id, level) in new[] { ("directed-channel", 4), ("cast-down", 6), ("steady-spellcasting-tharr", 6) })
        {
            var option = FreeplayOptions.Find(id);
            Check($"{id} has native access at the printed Cleric level", option.Level == level && !FreeplayOptions.StarterUnlocks.Contains(id));
        }
        var build = new FreeplayBuild { HeroId = "tharr", Picks = [new(4, FreeplayOptions.Class, "directed-channel"),
            new(6, FreeplayOptions.Class, "cast-down")] };
        var restored = JsonSerializer.Deserialize<FreeplayBuild>(JsonSerializer.Serialize(build.Copy()))!;
        var hero = PresetCharacters.BuildFreeplay(restored, 6);
        Check("Saved Cleric choices grant native channel features and Cast Down", hero.Features.ActiveFeatures.OfType<DirectedChannelFeature>().Any()
            && hero.Features.ActiveFeatures.SelectMany(feature => feature.GrantedActions).OfType<CastDownAction>().Any());
        restored.Picks.RemoveAll(pick => pick.Level == 6); restored.Picks.Add(new(6, FreeplayOptions.Class, "steady-spellcasting-tharr"));
        Check("The existing Steady Spellcasting unlock uses the shared feature", PresetCharacters.BuildFreeplay(restored, 6)
            .Features.ActiveFeatures.OfType<SteadySpellcastingFeature>().Any());
    }
}

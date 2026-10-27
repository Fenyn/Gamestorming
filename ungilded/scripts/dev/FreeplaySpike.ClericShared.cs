using System.Linq;
using System.Text.Json;
using PF2e.RuleEvents.Features;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckClericSharedAccess()
    {
        foreach (var (id, level) in new[] { ("resilient-mind", 2), ("prayer-touched-weapon", 4),
            ("undying-conviction", 4), ("detonating-spell", 6) })
            Check($"{id} uses its printed level and requires an unlock", FreeplayOptions.Find(id).Level == level
                && FreeplayOptions.Find(id).Heroes.Contains("tharr") && !FreeplayOptions.StarterUnlocks.Contains(id));

        var build = new FreeplayBuild { HeroId = "tharr", Picks = [new(2, FreeplayOptions.Class, "resilient-mind"),
            new(4, FreeplayOptions.Class, "prayer-touched-weapon"), new(6, FreeplayOptions.Class, "detonating-spell")] };
        var saved = JsonSerializer.Deserialize<FreeplayBuild>(JsonSerializer.Serialize(build.Copy()))!;
        var hero = PresetCharacters.BuildFreeplay(saved, 6);
        Check("Saved Cleric builds restore the shared mental defense and spell actions", hero.Features.ActiveFeatures.OfType<ResilientMindFeature>().Any()
            && hero.Features.ActiveFeatures.OfType<PrayerTouchedWeaponFeature>().Any()
            && hero.Features.ActiveFeatures.OfType<DetonatingSpellFeature>().Any());
        Check("Prayer-Touched Weapon retains its deity prerequisite", hero.BuildChoices.Deity.LegacyGoodAligned
            && ClericFeatCatalog.Create("prayer-touched-weapon").MeetsPrerequisites(hero));
        Check("Undying Conviction stays unavailable to the healing-font roster build",
            !ClericFeatCatalog.Create("undying-conviction").MeetsPrerequisites(hero)
            && FreeplayOptions.Eligible(build, new(4, FreeplayOptions.Class), hero).All(option => option.Id != "undying-conviction"));

        var prayer = ActionDetails.ForOption(FreeplayOptions.Find("prayer-touched-weapon"));
        Check("Prayer-Touched Weapon shows a free action and a framed modified Strike", prayer[0].Use == ActionUseKind.FreeAction
            && prayer.Skip(1).Any(card => card.Id == "strike" && card.Fields.Any(field => field.Label == "Relation" && field.Value == "Modified action")
                && card.Fields.Any(field => field.Label == "Additional damage" && field.Value.Contains("1d6 vitality"))));
        var detonation = ActionDetails.ForOption(FreeplayOptions.Find("detonating-spell"));
        Check("Detonating Spell shows its action and a framed modified cast", detonation[0].ActionCost == 1
            && detonation.Skip(1).Any(card => card.Id == "cast-a-spell" && card.Fields.Any(field => field.Label == "Relation" && field.Value == "Modified action")
                && card.Fields.Any(field => field.Label == "Splash")));
    }
}

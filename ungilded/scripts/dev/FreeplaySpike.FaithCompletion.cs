using System.Linq;
using System.Text.Json;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using PF2e.Utilities;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckClericFaithCompletion()
    {
        Check("Splinter Faith has native and Freeplay entries", ClericFeatCatalog.Ids.Contains("splinter-faith")
            && FreeplayOptions.Find("splinter-faith").Factory().FeatureId == "splinter-faith");
        var splinter = new FreeplayBuild { HeroId = "tharr", Doctrine = "cloistered-cleric", DoctrineDomain = "protection",
            SplinterDomains = ["protection", "healing", "fire", "repose"], Picks = [new(1, FreeplayOptions.Class, "splinter-faith")] };
        var sect = PresetCharacters.BuildFreeplay(splinter, 6);
        Check("Splinter Faith replaces the domain list without mutating the deity", DeityDomainRules.Primary(sect).Select(domain => domain.DefinitionId)
            .ToHashSet().SetEquals(splinter.SplinterDomains) && sect.BuildChoices.Deity.Domains.Any(domain => domain.DefinitionId == "sun"));
        Check("Cloistered doctrine can grant an outside Splinter domain", sect.Spellcasting.LeveledSpells.Any(spell => spell.SpellId == "protectors-sacrifice"));
        var json = JsonSerializer.Deserialize<FreeplayBuild>(JsonSerializer.Serialize(splinter.Copy()))!;
        Check("Splinter selections survive build copy and JSON", json.SplinterDomains.SequenceEqual(splinter.SplinterDomains)
            && PresetCharacters.BuildFreeplay(json, 6).Features.ActiveFeatures.OfType<SplinterFaithFeature>().Any());
        var twoOutside = splinter.Copy(); twoOutside.SplinterDomains = ["protection", "magic", "fire", "healing"];
        Check("Two outside domains fail native Splinter prerequisites", !PresetCharacters.BuildFreeplay(twoOutside, 6).Features.ActiveFeatures.OfType<SplinterFaithFeature>().Any());
        var later = splinter.Copy(); later.Picks = [new(2, FreeplayOptions.Class, "splinter-faith")];
        Check("A normal later-level pick cannot change faith", !PresetCharacters.BuildFreeplay(later, 6).Features.ActiveFeatures.OfType<SplinterFaithFeature>().Any());
        later.SplinterRetrained = true;
        Check("Retraining authorizes a later-level Splinter choice", PresetCharacters.BuildFreeplay(later, 6).Features.ActiveFeatures.OfType<SplinterFaithFeature>().Any());
        var magicScholar = PresetCharacters.BuildFreeplay(new() { HeroId = "tharr", Deity = "thessora", Doctrine = "cloistered-cleric" }, 1);
        var weapons = FreeplayEquipmentChoices.For(FreeplayRoster.Find("tharr"), FreeplayEquipmentSlot.Weapon, magicScholar, new());
        Check("Changing faith grants its basic weapon while enforcing the previous weapon's proficiency", weapons.Any(choice => choice.Id == "staff" && choice.CanEquip)
            && weapons.Any(choice => choice.Id == "scimitar" && !choice.CanEquip));
        using var session = new FreeplaySession(new() { RespecAllowed = true, Run = new() { Level = 2, Party = [later.Copy()],
            Current = new(1, FreeplayNodeKind.Retraining, 0, "forest", ""), CurrentResolved = true } }, Rules);
        Check("Retraining can reconfigure an existing Splinter feat", session.Retrain("tharr", "splinter-faith", later)
            && session.Heroes.Single().Features.ActiveFeatures.OfType<SplinterFaithFeature>().Any());
        session.Run.Drafts.Add(new() { HeroId = "tharr", Level = 4, Slot = FreeplayOptions.Class });
        Check("Saved retraining permission does not offer Splinter in ordinary later drafts", session.PrepareDraft()?.Options.Contains("splinter-faith") != true);
    }
}

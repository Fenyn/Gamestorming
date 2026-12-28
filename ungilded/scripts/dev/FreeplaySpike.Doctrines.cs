using System.Linq;
using System.Text.Json;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckClericDoctrines()
    {
        var legacy = JsonSerializer.Deserialize<FreeplayBuild>("{\"HeroId\":\"tharr\"}")!;
        Check("Old Cleric saves retain Warpriest doctrine", legacy.Doctrine == "warpriest"
            && PresetCharacters.BuildFreeplay(legacy, 1).Features.ActiveFeatures.OfType<ShieldBlockFeature>().Count() == 1);
        var warpriest = new FreeplayBuild { HeroId = "tharr", Doctrine = "warpriest", Picks =
            [new(2, FreeplayOptions.Class, "warpriests-armor")] };
        var armored = PresetCharacters.BuildFreeplay(warpriest, 2);
        Check("Warpriest's Armor unlocks heavy armor at level two", FreeplayOptions.Find("warpriests-armor").Level == 2
            && !FreeplayOptions.StarterUnlocks.Contains("warpriests-armor")
            && FreeplayEquipment.ArmorProficiency(armored, ArmorCategory.Heavy) == ProficiencyLevel.Trained);
        var cloistered = FreeplayDoctrines.Change(warpriest, "cloistered-cleric", "truth", 3);
        var trained = new FreeplayBuild { HeroId = "tharr", Doctrine = "warpriest", Picks =
            [new(2, FreeplayOptions.Class, "healing-hands"), new(4, FreeplayOptions.Class, "warpriests-armor")] };
        var retrained = FreeplayDoctrines.Change(trained, "cloistered-cleric", "truth", 4);
        Check("Doctrine switching preserves compatible feats and removes Warpriest-only feats", retrained.Picks.Any(p => p.Option == "healing-hands")
            && retrained.Picks.All(p => p.Option != "warpriests-armor")
            && cloistered.Picks.All(p => p.Option != "warpriests-armor") && cloistered.Armor == "");
        var copied = cloistered.Copy(); var saved = JsonSerializer.Deserialize<FreeplayBuild>(JsonSerializer.Serialize(copied))!;
        var cloth = PresetCharacters.BuildFreeplay(saved, 3);
        Check("Cloistered doctrine and its domain survive copying and JSON", saved.Doctrine == "cloistered-cleric" && saved.DoctrineDomain == "truth"
            && cloth.Spellcasting.LeveledSpells.Any(spell => spell.SpellId == "word-of-truth") && cloth.Spellcasting.MaxFocusPoints == 1);
        Check("Cloistered Cleric keeps its favored scimitar and loses martial and armor training", FreeplayEquipment.Proficient(cloth, "scimitar")
            && !FreeplayEquipment.Proficient(cloth, "battle-axe") && FreeplayEquipment.ArmorProficiency(cloth, ArmorCategory.Medium) == ProficiencyLevel.Untrained);
        Check("A free doctrine domain cannot be chosen again in a class-feat slot", FreeplayOptions.Eligible(saved, new(2, FreeplayOptions.Class), cloth)
            .All(option => option.Id != "domain-initiate-truth"));
        var withDomain = saved.Copy(); withDomain.Picks.Add(new(2, FreeplayOptions.Class, "domain-initiate-fire"));
        var expanded = PresetCharacters.BuildFreeplay(withDomain, 3);
        Check("A cloistered Cleric can learn a second domain with a normal feat", expanded.Spellcasting.MaxFocusPoints == 2
            && expanded.Spellcasting.LeveledSpells.Any(spell => spell.SpellId == "fire-ray"));
        var changedDomain = FreeplayDoctrines.Change(withDomain, "cloistered-cleric", "fire", 3);
        Check("Changing the free domain removes a duplicate paid domain pick", changedDomain.Picks.All(p => p.Option != "domain-initiate-fire")
            && PresetCharacters.BuildFreeplay(changedDomain, 3).Spellcasting.MaxFocusPoints == 1);
        var restored = FreeplayDoctrines.Change(saved, "warpriest", "truth", 3);
        Check("Switching back removes the free domain and restores Shield Block", PresetCharacters.BuildFreeplay(restored, 3).Spellcasting.MaxFocusPoints == 0
            && PresetCharacters.BuildFreeplay(restored, 3).Features.ActiveFeatures.OfType<ShieldBlockFeature>().Any());
    }
}

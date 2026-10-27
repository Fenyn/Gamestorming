using System.IO;
using System.Linq;
using System.Text.Json;
using Godot;
using PF2e.RuleEvents.Features;
using Ungilded.Data;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

/// <summary>Remaster Sorcerer feats through level 6 are offered to Flick at their level, and every Remaster bloodline builds.</summary>
public partial class SpellCoverageSpike
{
    private void CheckSorcererFeats()
    {
        var feats = FeatLookup.ClassFeats("sorcerer", 6).OrderBy(f => f.Level).ThenBy(f => f.Slug).ToList();
        Check("pack has Sorcerer feats through level 6", feats.Count > 0);
        int offered = 0, legacy = 0;
        foreach (var feat in feats)
        {
            if (!FeatIsRemaster(feat.Slug)) { legacy++; continue; }
            string optionId = feat.Slug switch
            {
                "widen-spell" => "widen-spell-flick", "steady-spellcasting" => "steady-spellcasting-flick",
                "quickened-casting" => "quickened-casting-flick", _ => feat.Slug,
            };
            bool ok = FreeplayOptions.All.Any(o => o.Id == optionId && o.Heroes.Contains("flick") && o.Level == feat.Level);
            if (ok) offered++;
            else GD.Print($"  Sorcerer feat not offered to Flick at level {feat.Level}: {feat.Slug}");
        }
        Check($"every Remaster Sorcerer feat through level 6 is a Flick option at its level ({offered} offered, {legacy} legacy filtered)",
            offered == feats.Count - legacy);

        var bloodlines = SorcererBloodlineCatalog.Ids.Where(id => SorcererBloodlineCatalog.Get(id).Remaster).OrderBy(id => id).ToArray();
        Check($"freeplay offers the {bloodlines.Length} Remaster bloodlines", bloodlines.Length == 11 && FreeplayBloodlines.Available.SequenceEqual(bloodlines));
        foreach (string id in bloodlines)
        {
            string choice = FreeplayBloodlines.Choice(id, null);
            var hero = Ungilded.Presets.PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "flick", Bloodline = id, BloodlineChoice = choice }, 5);
            var feature = SorcererBloodlineFeature.Get(hero);
            Check($"{id}: Flick builds with the bloodline and its focus spell", feature?.Bloodline.Id == id
                && hero.Spellcasting.LeveledSpells.Any(s => s.Spell.IsFocusSpell && s.SpellId == feature.Bloodline.InitialFocusSpellId));
        }
    }

    private static bool FeatIsRemaster(string slug)
    {
        string classFeats = Path.Combine(PackRoot(), "feats", "class");
        string? file = Directory.EnumerateFiles(classFeats, slug + ".json", SearchOption.AllDirectories).FirstOrDefault();
        if (file == null) return false;
        using var doc = JsonDocument.Parse(File.ReadAllText(file));
        return doc.RootElement.GetProperty("system").GetProperty("publication").GetProperty("remaster").GetBoolean();
    }
}

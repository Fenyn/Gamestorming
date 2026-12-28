using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Text.RegularExpressions;
using Godot;
using PF2e.Actions;
using PF2e.Spellcasting.Catalog;
using Ungilded.Data;
using Ungilded.Presets;

namespace Ungilded.Dev;

/// <summary>
/// Wizard school spells (WIZFOCUS-1) and the uncommon curriculum spells (WIZ-1): Fenwick casts the school spells, and
/// every Remaster school's initial school spell and rank 0-3 curriculum resolve in the Core catalog.
/// </summary>
public partial class SpellCoverageSpike
{
    private static readonly HashSet<string> WizardSchoolSpells = new()
    {
        "force-bolt", "protective-wards", "earthworks", "charming-push", "scramble-body", "fortify-summoning", "hand-of-the-apprentice",
        "friendly-push", "unexpected-windfall", "augmented-body", "halcyon-mists", "grasping-vine", "debilitating-terror",
    };

    /// <summary>Schools that need the Runelord class archetype. Their sin spells are not built yet.</summary>
    private static readonly HashSet<string> DeferredSchools = new()
        { "school-of-thassilonian-rune-magic", "runelord", "envy", "gluttony", "greed", "lust", "pride", "sloth", "wrath" };

    /// <summary>Curriculum spells Core cannot model yet, with the reason printed by the check.</summary>
    private static readonly Dictionary<string, string> NotBuilt = new()
    {
        ["Trade Items"] = "Core has no item swap between creatures",
        ["Needle Darts"] = "the spell is not under the ORC licence",
        ["Wooden Double"] = "the spell is not under the ORC licence",
    };

    static SpellCoverageSpike()
    {
        Setups["fortify-summoning"] = async a =>
        {
            var before = a.Scope.Registry.All.ToHashSet();
            var summon = AddSpell(a.Caster, "summon-animal");
            await a.Executor.ExecuteCast(a.Caster, summon.SpellId, -1, null);
            a.Target = a.Scope.Registry.All.FirstOrDefault(c => !before.Contains(c));
            a.Caster.Spellcasting.LeveledSpells.Remove(summon);
        };
    }

    /// <summary>Fenwick at the spike level for a wizard school spell, or null for every other spell.</summary>
    private static PF2e.Core.PF2eCharacter? WizardCaster(SpellCastAction spell)
    {
        if (!WizardSchoolSpells.Contains(spell.SpellId)) return null;
        var hero = PresetCharacters.BuildFreeplay(new Freeplay.FreeplayBuild { HeroId = PresetCharacters.FenwickId }, CasterLevel);
        hero.TeamId = 1;
        return hero;
    }

    /// <summary>The pack file name of a spell, which stays the same when the game shows its own name.</summary>
    private static string PackSlug(string name) => name.ToLowerInvariant().Replace("'", "").Replace(' ', '-');

    /// <summary>Every Remaster wizard school in the pack: its initial school spell and its rank 0-3 curriculum are Core spells.</summary>
    private void CheckWizardSchools()
    {
        string features = Path.Combine(PackRoot(), "class-features");
        var link = new Regex(@"spells-srd\.Item\.([^\]]+)\]");
        var byName = SpellCatalog.Ids.Select(SpellCatalog.Create).GroupBy(s => s.ActionName.ToLowerInvariant())
            .ToDictionary(g => g.Key, g => g.First().SpellId);
        int schools = 0;
        var missing = new List<string>();
        foreach (string file in Directory.EnumerateFiles(features, "*.json"))
        {
            using var doc = JsonDocument.Parse(File.ReadAllText(file));
            if (doc.RootElement.ValueKind != JsonValueKind.Object || !doc.RootElement.TryGetProperty("system", out var system)) continue;
            string slug = Path.GetFileNameWithoutExtension(file);
            if (!system.GetProperty("traits").GetProperty("value").EnumerateArray().Any(t => t.GetString() == "wizard")) continue;
            if (!system.TryGetProperty("publication", out var publication) || publication.ValueKind != JsonValueKind.Object
                || !publication.TryGetProperty("remaster", out var remaster) || remaster.ValueKind != JsonValueKind.True) continue;
            string text = system.GetProperty("description").GetProperty("value").GetString() ?? "";
            int school = text.IndexOf("School Spell", System.StringComparison.Ordinal);
            if (!text.Contains("Curriculum") && school < 0) continue;
            if (DeferredSchools.Contains(slug)) { GD.Print($"  wizard school deferred: {slug}"); continue; }
            schools++;
            string curriculum = school >= 0 ? text[..school] : text;
            int fourth = curriculum.IndexOf("4th", System.StringComparison.Ordinal);
            if (fourth >= 0) curriculum = curriculum[..fourth];
            var names = link.Matches(curriculum).Select(m => m.Groups[1].Value).ToList();
            if (school >= 0)
            {
                string schoolText = text[school..];
                int advanced = schoolText.IndexOf("advanced", System.StringComparison.OrdinalIgnoreCase);
                var initial = link.Match(advanced >= 0 ? schoolText[..advanced] : schoolText);
                if (initial.Success) names.Add(initial.Groups[1].Value);
            }
            foreach (string name in names)
            {
                if (byName.ContainsKey(name.ToLowerInvariant()) || SpellCatalog.Has(PackSlug(name))) continue;
                if (NotBuilt.TryGetValue(name, out var reason)) GD.Print($"  wizard curriculum spell not built: {slug}: {name} ({reason})");
                else missing.Add($"{slug}: {name}");
            }
        }
        foreach (string line in missing) GD.Print($"  wizard school spell missing from SpellCatalog: {line}");
        Check($"every Remaster wizard school's initial spell and rank 0-3 curriculum are Core spells ({schools} schools)", schools > 0 && missing.Count == 0);
    }
}

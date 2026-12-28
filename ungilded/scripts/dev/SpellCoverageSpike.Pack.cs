using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using Godot;
using PF2e.Spellcasting.Catalog;
using Ungilded.Autoload;

namespace Ungilded.Dev;

/// <summary>The in-scope spell ids read from the pack, and the catalog completeness check.</summary>
public partial class SpellCoverageSpike
{
    private sealed record PackSpell(string Id, int Rank, bool Focus);

    private const int MaxRank = 3;
    private const string OpenLicence = "ORC";

    private static string PackRoot()
    {
        string root = ProjectSettings.GetSetting(DataManager.PackPathSetting, DataManager.DefaultPackPath).AsString();
        return string.IsNullOrWhiteSpace(root) ? DataManager.DefaultPackPath : root;
    }

    /// <summary>Remaster common spells under the ORC licence, of rank 3 or lower with a tradition (no rituals, no focus spells),
    /// plus the Remaster sorcerer focus spells of rank 3 or lower.</summary>
    private static List<PackSpell> ReadPackScope()
    {
        string spells = Path.Combine(PackRoot(), "spells");
        var result = new List<PackSpell>();
        foreach (string file in Directory.EnumerateFiles(spells, "*.json", SearchOption.AllDirectories))
        {
            string relative = Path.GetRelativePath(spells, file).Replace('\\', '/');
            if (!relative.StartsWith("spells/") && !relative.StartsWith("focus/")) continue;
            using var doc = JsonDocument.Parse(File.ReadAllText(file));
            if (doc.RootElement.ValueKind != JsonValueKind.Object) continue;
            if (!doc.RootElement.TryGetProperty("system", out var system)) continue;
            if (!system.TryGetProperty("publication", out var publication)
                || !publication.TryGetProperty("remaster", out var remaster) || remaster.ValueKind != JsonValueKind.True) continue;
            if (publication.GetProperty("license").GetString() != OpenLicence) continue;
            var traits = system.GetProperty("traits");
            var values = traits.TryGetProperty("value", out var v) ? v.EnumerateArray().Select(e => e.GetString() ?? "").ToHashSet() : new();
            int level = system.GetProperty("level").GetProperty("value").GetInt32();
            string id = system.TryGetProperty("slug", out var slug) && slug.ValueKind == JsonValueKind.String
                ? slug.GetString()! : Path.GetFileNameWithoutExtension(file);
            if (values.Contains("focus"))
            {
                if (values.Contains("sorcerer") && level <= MaxRank) result.Add(new PackSpell(id, level, true));
                continue;
            }
            if (traits.TryGetProperty("rarity", out var rarity) && rarity.GetString() != "common") continue;
            if (!traits.TryGetProperty("traditions", out var traditions) || traditions.GetArrayLength() == 0) continue;
            if (system.TryGetProperty("ritual", out var ritual) && ritual.ValueKind == JsonValueKind.Object) continue;
            int rank = values.Contains("cantrip") ? 0 : level;
            if (rank <= MaxRank) result.Add(new PackSpell(id, rank, false));
        }
        return result.OrderBy(s => s.Focus).ThenBy(s => s.Rank).ThenBy(s => s.Id, System.StringComparer.Ordinal).ToList();
    }

    private void CheckCatalogCompleteness(List<PackSpell> scope)
    {
        int cantrips = scope.Count(s => !s.Focus && s.Rank == 0);
        int leveled = scope.Count(s => !s.Focus && s.Rank > 0);
        int focus = scope.Count(s => s.Focus);
        GD.Print($"  pack scope: {cantrips} cantrips, {leveled} rank 1-3 spells, {focus} sorcerer focus spells");
        Check("pack scope is 278 ORC Remaster spells and 22 sorcerer focus spells", cantrips + leveled == 278 && focus == 22);
        var missing = scope.Where(s => !SpellCatalog.Has(s.Id)).Select(s => s.Id).ToList();
        foreach (string id in missing) GD.Print($"  missing from SpellCatalog: {id} ({LaneOf(id)})");
        Check($"every in-scope id resolves in SpellCatalog ({scope.Count - missing.Count}/{scope.Count})", missing.Count == 0);
        var unassigned = scope.Where(s => LaneOf(s.Id) == "UNASSIGNED").Select(s => s.Id).ToList();
        foreach (string id in unassigned) GD.Print($"  no lane in the plan table: {id}");
    }
}

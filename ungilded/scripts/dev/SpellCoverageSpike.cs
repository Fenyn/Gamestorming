using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Events;
using PF2e.Spellcasting.Catalog;
using Ungilded.Autoload;
using Ungilded.Data;

namespace Ungilded.Dev;

/// <summary>
/// Coverage of the Remaster spell scope (ranks 0-3 and the sorcerer focus spells): every pack id resolves
/// in SpellCatalog, every catalog spell casts in a small encounter with a visible result and the right
/// cost, every spell has detail rows, and every Remaster Sorcerer feat through level 6 is offered to Flick.
/// </summary>
public partial class SpellCoverageSpike : SpikeBase
{
    /// <summary>Spells the spike does not cast, each with the reason.</summary>
    private static readonly Dictionary<string, string> Skipped = new()
    {
        ["pet-cache"] = "targets the caster's own companion; Flick has none (plan question 8)",
        ["familiars-face"] = "targets the caster's own familiar or animal companion; Flick has none (plan question 8)",
    };

    protected override async Task RunSpikeAsync(DataManager data)
    {
        var clock = Stopwatch.StartNew();
        var scope = ReadPackScope();
        CheckCatalogCompleteness(scope);

        var ids = SpellCatalog.Ids.OrderBy(LaneOf).ThenBy(id => id, StringComparer.Ordinal).ToList();
        var inScope = scope.Select(s => s.Id).ToHashSet();
        foreach (string extra in ids.Where(id => !inScope.Contains(id)))
            GD.Print($"  catalog id outside the pack scope: {extra} ({LaneOf(extra)})");

        CheckHover(ids);

        var results = new List<CastResult>();
        foreach (string id in ids)
        {
            if (Skipped.TryGetValue(id, out var reason)) { results.Add(new(id, LaneOf(id), Verdict.Skip, reason, "-")); continue; }
            var result = await CastOne(data, id);
            results.Add(result);
            GD.Print($"  [{result.Verdict.ToString().ToUpperInvariant()}] {result.Lane} {id} ({result.Path}): {result.Detail}");
        }
        double castSeconds = clock.Elapsed.TotalSeconds;

        CheckSorcererFeats();
        CheckWizardSchools();
        PrintSummary(results);
        Check($"every catalog spell casts with an outcome and its cost ({results.Count(r => r.Verdict == Verdict.Pass)}/{results.Count})",
            results.All(r => r.Verdict != Verdict.Fail));
        GD.Print($"  runtime: casts {castSeconds:F1} s, total {clock.Elapsed.TotalSeconds:F1} s");
    }

    private void CheckHover(List<string> ids)
    {
        var empty = new List<string>();
        var noRules = new List<string>();
        var markup = new List<string>();
        foreach (string id in ids)
        {
            try
            {
                var spell = SpellCatalog.Create(id);
                var details = new[] { ActionDetails.ForAction(spell) }.Concat(ActionDetails.ForSpellVariants(spell)).ToArray();
                if (details.Any(d => d.Fields.Count == 0)) empty.Add($"{id}: no detail rows");
                if (details.Any(d => string.IsNullOrWhiteSpace(d.RulesText))) noRules.Add($"{id}: no rules text");
                var left = RulesTextCleaner.Leftovers.Where(l => details.Any(d => d.RulesText.Contains(l, StringComparison.Ordinal))).ToArray();
                if (left.Length > 0) markup.Add($"{id}: rules text keeps {string.Join(" ", left)}");
            }
            catch (Exception e) { empty.Add($"{id}: {e.GetType().Name}: {e.Message}"); }
        }
        foreach (string line in empty.Concat(noRules).Concat(markup)) GD.Print($"  hover: {line}");
        Check($"every catalog spell has detail rows ({ids.Count - empty.Count}/{ids.Count})", empty.Count == 0);
        Check($"every catalog spell hover has rules text ({ids.Count - noRules.Count}/{ids.Count})", noRules.Count == 0);
        Check($"no catalog spell hover keeps Foundry markup ({ids.Count - markup.Count}/{ids.Count})", markup.Count == 0);
    }

    private static void PrintSummary(List<CastResult> results)
    {
        GD.Print("  lane         total  pass  fail  skip");
        foreach (var lane in results.GroupBy(r => r.Lane).OrderBy(g => g.Key))
            GD.Print($"  {lane.Key,-12} {lane.Count(),5} {lane.Count(r => r.Verdict == Verdict.Pass),5} {lane.Count(r => r.Verdict == Verdict.Fail),5} {lane.Count(r => r.Verdict == Verdict.Skip),5}");
        GD.Print($"  {"all",-12} {results.Count,5} {results.Count(r => r.Verdict == Verdict.Pass),5} {results.Count(r => r.Verdict == Verdict.Fail),5} {results.Count(r => r.Verdict == Verdict.Skip),5}");
        foreach (var fail in results.Where(r => r.Verdict == Verdict.Fail))
            GD.Print($"  FAIL {fail.Id} ({fail.Lane}, {fail.Path}): {fail.Detail}");
        foreach (var skip in results.Where(r => r.Verdict == Verdict.Skip))
            GD.Print($"  SKIP {skip.Id} ({skip.Lane}): {skip.Detail}");
    }
}

using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Freeplay;

/// <summary>
/// Drops saved picks that no longer resolve: options removed from the catalog (legacy feats) and picks in slots the
/// class no longer has (the level 1 class feat of the Wizard, Sorcerer and Cleric). The slot stays open, so the next draft offers it again.
/// </summary>
public static class FreeplayPickRepair
{
    /// <summary>Feats that came back under another id.</summary>
    private static readonly Dictionary<string, string> Renamed = new() { ["eidolons-opportunity"] = "eidolons-retort" };

    public static void Repair(FreeplayProgress progress)
    {
        var known = FreeplayOptions.All.Select(o => o.Id).ToHashSet();
        progress.Unlocked.RemoveWhere(id => !FreeplayUnlocks.Known.Contains(id));
        foreach (var build in progress.Builds.Values.Concat(progress.Commitments.Values.Select(c => c.Build))) Repair(build, known);
        foreach (var build in progress.Run?.Party ?? new List<FreeplayBuild>()) Repair(build, known);
    }

    /// <summary>Remove the build's unresolvable picks. Returns how many were removed.</summary>
    public static int Repair(FreeplayBuild build, IReadOnlySet<string>? known = null)
    {
        known ??= FreeplayOptions.All.Select(o => o.Id).ToHashSet();
        if (FreeplayRoster.All.All(h => h.Id != build.HeroId)) return 0;
        for (int i = 0; i < build.Picks.Count; i++)
            if (Renamed.TryGetValue(build.Picks[i].Option, out string? now)) build.Picks[i] = build.Picks[i] with { Option = now };
        return build.Picks.RemoveAll(pick => !known.Contains(pick.Option)
            || !FreeplayOptions.Slots(build.HeroId, pick.Level, build.Instinct).Contains(new FreeplaySlot(pick.Level, pick.Slot)));
    }
}

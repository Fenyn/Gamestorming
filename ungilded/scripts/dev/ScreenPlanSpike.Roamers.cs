using System.Linq;
using Godot;
using Ungilded.Content;
using Ungilded.World;

namespace Ungilded.Dev;

/// <summary>
/// Roamers against the plan (design/onboarding/sewer_polish.md, C). Each roam line's wander box,
/// its home plus or minus its range, lies inside its screen and holds none of the screen's barred
/// tiles (<see cref="RoamerGround"/>: exits, landing tiles, story, examine and chest spots), so its
/// home is off them and it cannot wander onto a story spot. Each screen's roamers roll the table
/// <see cref="RoamerTablesByScreen"/> names for it, between one and <see cref="MaxRoamersPerScreen"/>
/// of them; an empty name means the screen has none. Each rat kind debuts in its story fight: only
/// the table <see cref="ViciousTable"/> rolls a Vicious Sewer Rat, its roamers stand only where the
/// route reaches after the spot <see cref="ViciousDebutSpot"/>, and no table rolls a Dire Sewer Rat.
/// </summary>
public partial class ScreenPlanSpike
{
    /// <summary>Screen id to the table its roamers roll; empty means the screen has no roamer. Every
    /// painted screen must be listed.</summary>
    [Export] public Godot.Collections.Dictionary<string, string> RoamerTablesByScreen { get; set; } = new();

    /// <summary>Most roamers one screen may hold.</summary>
    [Export] public int MaxRoamersPerScreen { get; set; } = 2;

    /// <summary>The one table that may roll a Vicious Sewer Rat.</summary>
    [Export] public string ViciousTable { get; set; } = "";

    /// <summary>The beat id of the story spot whose fight debuts the Vicious Sewer Rat (Encounter 3).
    /// Roamers of <see cref="ViciousTable"/> stand only where the route reaches after it.</summary>
    [Export] public string ViciousDebutSpot { get; set; } = "";

    private void CheckRoamers(WorldPlan world)
    {
        int count = 0;
        foreach (var plan in world.Floors.Values.OrderBy(p => p.Floor))
            foreach (var (id, def) in plan.Screens.OrderBy(pair => pair.Key))
            {
                CheckRoamerTables(id, def);
                if (def.Roamers.Count == 0) continue;
                var barred = RoamerGround.Barred(plan, id);
                foreach (var roamer in def.Roamers)
                {
                    count++;
                    var box = RoamerGround.WanderBox(roamer).ToList();
                    bool inside = box.All(t => t.x >= 0 && t.y >= 0 && t.x < def.Width && t.y < def.Height);
                    var hits = box.Where(t => barred.Contains(plan.Global(id, t))).Select(t => $"({t.x}, {t.y})").ToList();
                    Check($"{id}:{roamer.Id} at ({roamer.Tile.x}, {roamer.Tile.y}), {roamer.Table} range {roamer.Range}: the wander box is inside the screen"
                        + $" and clear of exits, landings and spots (hits: {(hits.Count == 0 ? "none" : string.Join(" ", hits))})",
                        inside && hits.Count == 0);
                }
            }
        GD.Print($"  [info] {count} roamers on the plan's screens");
        CheckTableKinds();
    }

    /// <summary>The screen's roamers roll the table its rule names, and there are one to
    /// <see cref="MaxRoamersPerScreen"/> of them, or none when the rule is empty.</summary>
    private void CheckRoamerTables(string id, ScreenDefinition def)
    {
        if (!RoamerTablesByScreen.TryGetValue(id, out var want))
        {
            Check($"{id} has a roamer rule in RoamerTablesByScreen", false);
            return;
        }
        var tables = def.Roamers.Select(r => r.Table).Distinct().ToList();
        bool ok = want.Length == 0
            ? def.Roamers.Count == 0
            : def.Roamers.Count >= 1 && def.Roamers.Count <= MaxRoamersPerScreen && tables.All(t => t == want);
        string rule = want.Length == 0 ? "none" : $"1 to {MaxRoamersPerScreen} on {want}";
        Check($"{id} roamers follow the rule ({rule}): {def.Roamers.Count} on {(tables.Count == 0 ? "no table" : string.Join(", ", tables))}", ok);
    }

    /// <summary>Vicious rats only in <see cref="ViciousTable"/>, which rolls one; Dire rats in no table.</summary>
    private void CheckTableKinds()
    {
        foreach (string table in RoamerTables.Names)
        {
            var kinds = RoamerTables.Creatures(table);
            bool vicious = kinds.Contains(PrologueBestiary.ViciousSewerRatId);
            Check($"table {table} ({string.Join(", ", kinds)}) {(table == ViciousTable ? "rolls" : "rolls no")} Vicious Sewer Rat and no Dire Sewer Rat",
                vicious == (table == ViciousTable) && !kinds.Contains(PrologueBestiary.DireSewerRatId));
        }
    }

    /// <summary>Every <see cref="ViciousTable"/> roamer stands on a route screen at or after the screen
    /// of <see cref="ViciousDebutSpot"/>, and on that screen behind the spot: walkable floor that
    /// avoids the spot does not join the route's entry to the roamer's home.</summary>
    private void CheckViciousAfterDebut(WorldPlan world, string startScreen, string startExit)
    {
        var route = Route(world, startScreen, startExit);
        int debut = route.FindIndex(r => world.PlanOf(r.Screen).Screens[r.Screen].Spots.Any(s => s.BeatId == ViciousDebutSpot));
        Check($"the route reaches the spot {ViciousDebutSpot} (route index {debut})", debut >= 0);
        if (debut < 0) return;
        foreach (var plan in world.Floors.Values)
            foreach (var (id, def) in plan.Screens)
                foreach (var roamer in def.Roamers.Where(r => r.Table == ViciousTable))
                {
                    int at = route.FindIndex(r => r.Screen == id);
                    bool behind = at > debut;
                    if (at == debut)
                    {
                        var (_, entry, _) = route[at];
                        var from = def.Exits.First(e => e.Id == entry).Tile;
                        var spot = def.Spots.First(s => s.BeatId == ViciousDebutSpot);
                        behind = !Reaches(def.Layout, from, roamer.Tile, spot);
                    }
                    Check($"{ViciousTable} roamer {id}:{roamer.Id} stands where the route reaches after {ViciousDebutSpot} (route index {at}, spot at {debut})",
                        behind);
                }
    }
}

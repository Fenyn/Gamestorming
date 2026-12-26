using System;
using System.Collections.Generic;
using System.Linq;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// Every floor of a field and the climbs between them (contract: <c>engineering/screens.md</c>,
/// "Floors"). Each floor is placed and merged on its own (<see cref="SegmentLayout.Build"/>), so
/// screens overlap only within a floor. A climb is a jump link whose two exits sit on different
/// floors; its two exit tiles must share global x and y, the ladder's top and foot.
/// </summary>
public sealed class WorldPlan
{
    public required IReadOnlyDictionary<int, FloorPlan> Floors { get; init; }

    /// <summary>Links whose exits sit on different floors, one per direction.</summary>
    public required IReadOnlyList<SegmentLink> Climbs { get; init; }

    /// <summary>Every screen's floor.</summary>
    public required IReadOnlyDictionary<string, int> FloorOf { get; init; }

    /// <summary>The floor plan that holds <paramref name="screenId"/>.</summary>
    public FloorPlan PlanOf(string screenId) => Floors[FloorOf[screenId]];

    /// <summary>Place every floor. A floor's layout starts from <paramref name="startId"/> when the
    /// screen is on it, else from its first screen in <paramref name="screens"/> order.</summary>
    public static WorldPlan Build(IReadOnlyList<ScreenDefinition> screens, IReadOnlyDictionary<string, PF2eVec> authored,
        string startId)
    {
        var floorOf = new Dictionary<string, int>();
        foreach (var screen in screens) floorOf[screen.Layout.Name] = screen.Floor;
        if (!floorOf.ContainsKey(startId))
            throw new InvalidOperationException($"Field start screen '{startId}' is not in the field.");

        // The start floor first, then each floor a climb reaches from a built one, so a floor with no
        // authored offsets is placed under or over its ladder.
        var groups = screens.GroupBy(s => s.Floor).ToDictionary(g => g.Key, g => g.ToList());
        var order = new List<int> { floorOf[startId] };
        order.AddRange(groups.Keys.Where(f => f != floorOf[startId]).OrderBy(f => Math.Abs(f - floorOf[startId])));

        var floors = new Dictionary<int, FloorPlan>();
        foreach (int floor in order)
        {
            var mine = groups[floor];
            var ids = mine.Select(s => s.Layout.Name).ToHashSet();
            var start = ids.Contains(startId) ? startId : mine[0].Layout.Name;
            var offsets = authored.Where(pair => ids.Contains(pair.Key)).ToDictionary(pair => pair.Key, pair => pair.Value);
            var elsewhere = floorOf.Keys.Where(id => !ids.Contains(id)).ToList();
            floors[floor] = SegmentLayout.Build(mine, offsets, start, elsewhere, Anchors(mine, floors));
        }

        var climbs = floors.Values.SelectMany(plan => plan.Links).Where(l => l.Kind == SegmentLinkKind.Climb).ToList();
        foreach (var climb in climbs) CheckClimb(climb, floors, floorOf);
        foreach (var plan in floors.Values) CheckArrivals(plan);
        return new WorldPlan { Floors = floors, Climbs = climbs, FloorOf = floorOf };
    }

    /// <summary>Offsets that put a floor's screens under or over the ladders that reach them from the
    /// floors already built: the foot's exit tile on the top's x and y.</summary>
    private static Dictionary<string, PF2eVec> Anchors(List<ScreenDefinition> mine, Dictionary<int, FloorPlan> built)
    {
        var anchors = new Dictionary<string, PF2eVec>();
        var byId = mine.ToDictionary(s => s.Layout.Name);
        foreach (var plan in built.Values)
            foreach (var climb in plan.Links.Where(l => l.Kind == SegmentLinkKind.Climb && byId.ContainsKey(l.ToScreen)))
            {
                var foot = byId[climb.ToScreen].Exits.FirstOrDefault(e => e.Id == climb.ToExit);
                if (foot.Id == null || anchors.ContainsKey(climb.ToScreen)) continue;
                var top = plan.ExitTile(climb.FromScreen, climb.FromExit);
                anchors[climb.ToScreen] = new PF2eVec(top.x - foot.Tile.x, top.y - foot.Tile.y);
            }
        return anchors;
    }

    /// <summary>No story spot may cover the tile the party lands on at an interact exit (a way out,
    /// a jump, a climb), or the spot would play as the party arrives. One that waits for the key may.</summary>
    private static void CheckArrivals(FloorPlan plan)
    {
        foreach (var link in plan.Links)
        {
            if (link.Kind == SegmentLinkKind.Seam) continue;
            var (tile, _) = plan.ArrivalTile(link.FromScreen, link.FromExit);
            foreach (var (id, screen) in plan.Screens)
                foreach (var spot in screen.Spots.Where(s => s.Kind != StorySpotKind.Examine))
                {
                    var corner = plan.Global(id, spot.Tile);
                    if (tile.x >= corner.x && tile.y >= corner.y && tile.x < corner.x + spot.Size.x && tile.y < corner.y + spot.Size.y)
                        throw new InvalidOperationException(
                            $"Spot {id}:{spot.Id} covers ({tile.x}, {tile.y}), where the party lands from {link.FromScreen}:{link.FromExit}.");
                }
        }
    }

    private static void CheckClimb(SegmentLink climb, Dictionary<int, FloorPlan> floors, Dictionary<string, int> floorOf)
    {
        var from = floors[floorOf[climb.FromScreen]];
        var to = floors[floorOf[climb.ToScreen]];
        if (!to.Screens[climb.ToScreen].Exits.Any(e => e.Id == climb.ToExit))
            throw new InvalidOperationException(
                $"Climb {climb.FromScreen}:{climb.FromExit} leads to {climb.ToScreen}:{climb.ToExit}, which does not exist.");
        var top = from.ExitTile(climb.FromScreen, climb.FromExit);
        var foot = to.ExitTile(climb.ToScreen, climb.ToExit);
        if (top != foot)
            throw new InvalidOperationException(
                $"Climb {climb.FromScreen}:{climb.FromExit} (floor {from.Floor}) -> {climb.ToScreen}:{climb.ToExit} (floor {to.Floor}): "
                + $"exit tiles at global ({top.x}, {top.y}) and ({foot.x}, {foot.y}) do not share x and y.");
    }
}

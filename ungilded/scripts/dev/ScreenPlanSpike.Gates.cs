using System.Collections.Generic;
using System.Linq;
using PF2e.MapGen;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// No gate can shut the party in. From the field's start, a flood over walkable floor and open
/// links, repeated each time it reaches a spot that opens a gate, must reach every screen and every
/// exit. A gate whose spot lies only beyond itself, or beyond another gate in a ring, fails.
/// </summary>
public partial class ScreenPlanSpike
{
    private void CheckGatesOpen(WorldPlan world, string startScreen, string startExit)
    {
        var screens = world.Floors.Values.SelectMany(p => p.Screens).ToDictionary(p => p.Key, p => p.Value);
        var links = world.Floors.Values.SelectMany(p => p.Links).ToDictionary(l => (l.FromScreen, l.FromExit));
        var seen = new HashSet<(string Screen, PF2eVec Tile)>();
        var opened = new HashSet<(string, string)>();
        var order = new List<string>();
        var queue = new Queue<(string Screen, PF2eVec Tile)>();

        void Visit(string screen, PF2eVec tile)
        {
            if (seen.Add((screen, tile))) queue.Enqueue((screen, tile));
        }

        Visit(startScreen, screens[startScreen].Exits.First(e => e.Id == startExit).Tile);
        while (queue.Count > 0)
        {
            while (queue.TryDequeue(out var at))
            {
                var def = screens[at.Screen];
                foreach (var step in FloorPlan.Sides)
                {
                    var next = new PF2eVec(at.Tile.x + step.x, at.Tile.y + step.y);
                    if (def.Layout.GetTile(next.x, next.y) is TileRole.Ground or TileRole.Bridge or TileRole.DifficultTerrain)
                        Visit(at.Screen, next);
                }
            }
            // Open what the reached spots open, then cross every reached exit that is not shut.
            foreach (var (id, def) in screens)
                foreach (var spot in def.Spots.Where(s => seen.Contains((id, s.Tile)))) opened.Add((id, spot.Id));
            foreach (var (id, def) in screens)
            {
                foreach (var exit in def.Exits.Where(e => seen.Contains((id, e.Tile))))
                {
                    if (exit.GateSpot is { } gate && !opened.Contains(gate)) continue;
                    if (exit.GateSpot != null && !order.Contains($"{id}:{exit.Id}")) order.Add($"{id}:{exit.Id}");
                    if (!links.TryGetValue((id, exit.Id), out var link) || !screens.TryGetValue(link.ToScreen, out var to)) continue;
                    Visit(link.ToScreen, to.Exits.First(e => e.Id == link.ToExit).Tile);
                }
            }
        }

        var gated = screens.SelectMany(p => p.Value.Exits.Where(e => e.GateSpot != null).Select(e => $"{p.Key}:{e.Id}")).ToList();
        Check($"every gate can be opened from the start ({string.Join(", then ", order)})", gated.All(order.Contains));
        var missed = screens.SelectMany(p => p.Value.Exits.Where(e => !seen.Contains((p.Key, e.Tile))).Select(e => $"{p.Key}:{e.Id}")).ToList();
        Check($"every exit of the {screens.Count} screens can be reached past the gates ({string.Join(", ", missed)})", missed.Count == 0);
        foreach (var (id, def) in screens)
            foreach (var exit in def.Exits.Where(e => e.GateSpot != null && links.TryGetValue((id, e.Id), out var l) && l.Kind == SegmentLinkKind.Climb))
            {
                var basin = FieldSegment.Basin(def.Layout, exit.Tile);
                bool channel = basin.Any(t => def.Layout.GetTile(t.x, t.y) == TileRole.Water);
                Check($"{id}:{exit.Id} is shut by water and stands in a basin joined to a channel ({basin.Count} tiles)", channel);
                Check($"no pack, chest or other exit of {id} stands in that basin",
                    def.Packs.All(p => !basin.Contains(p.Tile)) && def.Exits.All(e => e.Id == exit.Id || !basin.Contains(e.Tile))
                    && def.Spots.All(s => s.Kind != StorySpotKind.Chest || !basin.Contains(s.Tile)));
            }
    }
}

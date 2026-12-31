using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.MapGen;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// The floor the wall cutaway of a <see cref="FieldSegment"/> keeps in view: the lit room, and the
/// first steps past each of its seams, so a passage that runs on into the next room is not shut off
/// at the seam. Walls that hide only other rooms stand at full height.
/// </summary>
public partial class FieldCutaway : Node
{
    private FieldInputs _inputs = null!;
    private BuiltFloor _floor = null!;
    private FieldParty _party = null!;

    internal void Wire(FieldInputs inputs, BuiltFloor floor, FieldParty party)
    {
        _inputs = inputs;
        _floor = floor;
        _party = party;
    }

    private TerrainStage Stage => _inputs.Stage;
    private Node3D RoomLayer => _inputs.RoomLayer;
    private WorldState State => _inputs.State;
    private IMadeRooms? MadeRooms => _inputs.MadeRooms;

    /// <summary>Walking steps past a seam of the lit room that stay in view.</summary>
    [Export] public int SeamViewTiles { get; set; } = 2;

    /// <summary>The cut of each room on the built floor, found once so a room change costs no frame.</summary>
    private readonly Dictionary<string, CutawayMap> _roomCuts = new();

    /// <summary>The cut for the whole floor, as <see cref="CutForEveryRoom"/> shows it.</summary>
    private CutawayMap? _floorCut;

    /// <summary>Counts the cuts found, so one finished late for a floor since left is dropped.</summary>
    private int _cutBuild;

    internal IEnumerable<Func<bool>?> FindRoomCuts()
    {
        _roomCuts.Clear();
        _floorCut = null;
        ForgetSights();
        _cutBuild++;
        if (Stage.Cutaway?.Map is not { } map) yield break;
        var flooded = FloodedTiles();
        bool redraw = flooded.Count > 0;
        var (floors, blocks) = (RoomFloors(), SightBlocks());
        var finding = Task.Run(() => FindCuts(map, redraw ? flooded : null, floors, blocks));
        yield return StagedWork.Until(finding);
        TakeCuts(finding.GetAwaiter().GetResult(), redraw);
        yield return null;
    }

    private Dictionary<string, HashSet<(int X, int Y)>> RoomFloors() => _floor.Plan.Screens.Keys.ToDictionary(id => id, id => FloorInView(id, SeamViewTiles));

    /// <summary>The cut of the floor, rebuilt when <paramref name="flooded"/> is given, and of each room.
    /// Touches no node, so it may run off the main thread.</summary>
    private static FloorCuts FindCuts(CutawayMap map, HashSet<(int X, int Y)>? flooded,
        Dictionary<string, HashSet<(int X, int Y)>> floors, Func<int, int, bool> blocks)
    {
        if (flooded != null) map = map.WithFlood(flooded);
        var rooms = new ConcurrentDictionary<string, CutawayMap>();
        var sights = new ConcurrentDictionary<string, RoomSight>();
        Parallel.ForEach(floors, room =>
        {
            rooms[room.Key] = map.WithFloorInView(room.Value);
            sights[room.Key] = new RoomSight(room.Value, blocks);
        });
        return new FloorCuts(map, rooms, sights);
    }

    private sealed record FloorCuts(CutawayMap Floor, ConcurrentDictionary<string, CutawayMap> Rooms,
        ConcurrentDictionary<string, RoomSight> Sights);

    private void TakeCuts(FloorCuts cuts, bool redraw)
    {
        _floorCut = cuts.Floor;
        _roomCuts.Clear();
        foreach (var (id, cut) in cuts.Rooms) _roomCuts[id] = cut;
        if (redraw) Stage.Cutaway?.Redraw(cuts.Floor);
        FindSightCuts(cuts);
    }

    /// <summary>The floor under every basin still flooded, in the tiles of the stage's skirt layout.</summary>
    private HashSet<(int X, int Y)> FloodedTiles()
    {
        int margin = Stage.Skirt?.Margin ?? 0;
        var tiles = new HashSet<(int X, int Y)>();
        foreach (var (id, def) in _floor.Plan.Screens)
            foreach (var exit in def.Exits)
            {
                if (exit.GateSpot == null || State.DrainedExits.Contains((id, exit.Id))) continue;
                foreach (var tile in WaterLevels.Basin(def.Layout, exit.Tile))
                {
                    var at = _floor.Plan.Merged(_floor.Plan.Global(id, tile));
                    tiles.Add((at.x + margin, at.y + margin));
                }
            }
        return tiles;
    }

    /// <summary>Cut the walls round a drained basin down to its floor once its water has gone. The new
    /// cut is found while the water falls, so the change costs no long frame.</summary>
    internal void CutWhenDry(float seconds)
    {
        if (Stage.Cutaway?.Map is not { } map) return;
        int build = ++_cutBuild;
        var flooded = FloodedTiles();
        var (floors, blocks) = (RoomFloors(), SightBlocks());
        var cuts = Task.Run(() => FindCuts(map, flooded, floors, blocks));
        CreateTween().TweenCallback(Callable.From(() =>
        {
            if (build != _cutBuild) return;
            TakeCuts(cuts.GetAwaiter().GetResult(), redraw: true);
            CutForRoom(_floor.ActiveScreen, atOnce: false);
        })).SetDelay(seconds);
    }

    internal void CutForRoom(string screenId, bool atOnce)
    {
        _everyRoom = false;
        if (Stage.Cutaway is { } cutaway && _roomCuts.TryGetValue(screenId, out var map))
        {
            cutaway.Beyond = FloorInView(screenId, SeamViewTiles).Except(FloorInView(screenId, 0)).Concat(GapsOf(screenId)).ToList();
            cutaway.Show(map, atOnce);
        }
        CutForSight(arrive: true);
    }

    /// <summary>The floor and channels of <paramref name="screenId"/> in a gap one tile wide that leads into another room, in the
    /// tiles of the stage's skirt layout.</summary>
    private IEnumerable<(int X, int Y)> GapsOf(string screenId)
    {
        int margin = Stage.Skirt?.Margin ?? 0;
        var layout = _floor.Plan.Screens[screenId].Layout;
        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++)
            {
                var tile = _floor.Plan.Global(screenId, new PF2eVec(x, y));
                if (!Floor(0, 0) || !FloorPlan.Sides.Any(s => !layout.IsInBounds(x + s.x, y + s.y) && Floor(s.x, s.y) && !Floor(s.y, s.x) && !Floor(-s.y, -s.x))) continue;
                var merged = _floor.Plan.Merged(tile);
                yield return (merged.x + margin, merged.y + margin);

                bool Floor(int dx, int dy)
                {
                    var at = _floor.Plan.Merged(new PF2eVec(tile.x + dx, tile.y + dy));
                    return _floor.Plan.Layout.IsInBounds(at.x, at.y) && _floor.Plan.Layout.GetTile(at.x, at.y) is not (TileRole.Wall or TileRole.Empty or TileRole.Cover);
                }
            }
    }

    /// <summary>Every room is lit and cut for (<see cref="FieldSegment.LightAll"/>).</summary>
    internal bool ShowsEveryRoom => _everyRoom;

    private bool _everyRoom;

    internal void CutForEveryRoom()
    {
        _everyRoom = true;
        if (_floorCut == null || Stage.Cutaway is not { } cutaway) return;
        cutaway.Beyond = Array.Empty<(int X, int Y)>();
        cutaway.Show(_floorCut);
    }

    /// <summary>The open tiles of <paramref name="screenId"/> and the floor within
    /// <paramref name="past"/> steps of it, in the tiles of the stage's skirt layout.</summary>
    private HashSet<(int X, int Y)> FloorInView(string screenId, int past)
    {
        var tiles = new HashSet<(int X, int Y)>();
        var queue = new Queue<(PF2eVec Tile, int Steps)>();
        int margin = Stage.Skirt?.Margin ?? 0;
        bool Add(PF2eVec global)
        {
            var merged = _floor.Plan.Merged(global);
            return !IsShutSecret(merged.x + margin, merged.y + margin) && tiles.Add((merged.x + margin, merged.y + margin));
        }

        var layout = _floor.Plan.Screens[screenId].Layout;
        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++)
            {
                if (layout.GetTile(x, y) is TileRole.Wall or TileRole.Empty) continue;
                var global = _floor.Plan.Global(screenId, new PF2eVec(x, y));
                Add(global);
                if (_floor.Plan.IsFloor(global)) queue.Enqueue((global, 0));
            }
        while (queue.Count > 0)
        {
            var (tile, steps) = queue.Dequeue();
            if (steps >= past) continue;
            foreach (var side in FloorPlan.Sides)
            {
                var next = new PF2eVec(tile.x + side.x, tile.y + side.y);
                if (_floor.Plan.IsFloor(next) && Add(next)) queue.Enqueue((next, steps + 1));
            }
        }
        return tiles;
    }
}

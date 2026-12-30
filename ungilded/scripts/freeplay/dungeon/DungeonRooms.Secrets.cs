using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using PF2e.MapGen.Dungeons;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Freeplay;

/// <summary>The secret doors of the rooms. Each stands in its room from the start, shut, with a spot in front of it to open it from.</summary>
public sealed partial class DungeonRooms
{
    private const string SecretId = "secret";

    /// <summary>Metres over the floor the words stand at a secret door.</summary>
    private const float SecretCueHeight = 1.2f;

    /// <summary>Squares in front of a secret door from which it opens.</summary>
    private const int SecretDepth = 2;

    /// <summary>The link of the secret door a spot opens, or null for any other spot.</summary>
    public static int? SecretLink(string spot) => spot.StartsWith(SecretId) ? int.Parse(spot[SecretId.Length..]) : null;

    private readonly Dictionary<string, MapLayout> _floors = new();

    /// <summary>The ground of a room, that behind its shut secret doors with it.</summary>
    private MapLayout Floor(int floor, int room)
    {
        string id = DungeonRun.RoomId(floor, room);
        return _floors.TryGetValue(id, out var layout) ? layout : _floors[id] = Paint(floor, room, _ => true);
    }

    public MapLayout Shown(string room)
    {
        var (floor, index) = DungeonRun.Parse(room);
        return Layout(floor, index);
    }

    public IReadOnlyList<string> SecretExits(string room)
    {
        var (floor, index) = DungeonRun.Parse(room);
        var doors = _run.Layout.Floors[floor].Rooms[index].Doors;
        return Secrets(floor, index).Select(door => DungeonRun.DoorId(System.Array.IndexOf(doors, door))).ToList();
    }

    public string? SecretBehind(string room, string spot)
    {
        if (SecretLink(spot) is not { } link) return null;
        var (floor, index) = DungeonRun.Parse(room);
        return DungeonRun.DoorId(System.Array.FindIndex(_run.Layout.Floors[floor].Rooms[index].Doors, door => door.Link == link));
    }

    public MapLayout ShownWith(string room, string exit)
    {
        var (floor, index) = DungeonRun.Parse(room);
        var opened = _run.Layout.Floors[floor].Rooms[index].Doors[int.Parse(exit[1..])];
        return Paint(floor, index, door => door == opened);
    }

    private bool IsSecret(int floor, int room, string exit) => exit is not (DungeonRun.Up or DungeonRun.Down)
        && Secrets(floor, room).Contains(_run.Layout.Floors[floor].Rooms[room].Doors[int.Parse(exit[1..])]);

    /// <summary>The squares in front of a secret door, over its whole width.</summary>
    private static ScreenSpotData SecretSpot(DungeonDoor door, MapLayout layout)
    {
        var squares = RoomWalk.Squares(door.Exit, layout.Width, layout.Height).ToList();
        var way = RoomWalk.Out(door.Exit);
        var all = squares.SelectMany(square => Enumerable.Range(1, SecretDepth).Select(i => new PF2eVec(square.x - way.x * i, square.y - way.y * i))).ToList();
        var from = new PF2eVec(all.Min(at => at.x), all.Min(at => at.y));
        string id = $"{SecretId}{door.Link}";
        return new ScreenSpotData(id, from, StorySpotKind.Examine, id, new PF2eVec(all.Max(at => at.x) - from.x + 1, all.Max(at => at.y) - from.y + 1));
    }

    private void StandSecret(ScreenScene scene, int floor, DungeonDoor door, MapLayout layout)
    {
        var data = SecretSpot(door, layout);
        var spot = _kit.SpotScene.Instantiate<DungeonSpot>();
        spot.Name = spot.Id = spot.BeatId = data.Id;
        spot.Kind = StorySpotKind.Examine;
        spot.Verb = CueVerbs.Open;
        spot.CueHeight = SecretCueHeight;
        spot.LookOnly = !_run.IsNoticed(floor, door.Link);
        spot.Size = new Vector2I(data.Size.x, data.Size.y);
        spot.Position = new Vector3(data.Tile.x + data.Size.x * 0.5f, 0f, data.Tile.y + data.Size.y * 0.5f);
        var shape = spot.GetNode<CollisionShape3D>("Shape");
        shape.Shape = new BoxShape3D { Size = new Vector3(data.Size.x, DoorHeight, data.Size.y) };
        scene.Spots.AddChild(spot);
    }
}

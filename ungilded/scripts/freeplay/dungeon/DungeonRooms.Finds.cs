using System.Collections.Generic;
using System.Linq;
using Ungilded.Terrain;
using Vector3 = Godot.Vector3;

namespace Ungilded.Freeplay;

/// <summary>The finds of the rooms (<see cref="RoomDressing.Finds"/>).</summary>
public sealed partial class DungeonRooms
{
    private readonly Dictionary<string, RoomDressing?> _dressings = new();

    private RoomDressing? Dressing(int floor, int room)
    {
        string id = _run.Layout.Floors[floor].Rooms[room].RoomId;
        return _dressings.TryGetValue(id, out var dressing) ? dressing : _dressings[id] = RoomDressing.For(id);
    }

    private DungeonFindState? StateOf(int floor, int room, string find) => _run.State(floor, room).Finds?.Find(state => state.Id == find);

    /// <summary>The state of a find in the room the party is in, or null for one that was not dealt or is only looked at.</summary>
    public DungeonFindState? FindState(string find) => StateOf(_run.Floor, _run.Room, find);

    /// <summary>What a room shows to look at, and the finds dealt to it.</summary>
    private IEnumerable<RoomFind> Finds(int floor, int room) => (Dressing(floor, room)?.Finds ?? Enumerable.Empty<RoomFind>())
        .Where(find => find.Kind == RoomFindKind.Look || StateOf(floor, room, find.Id) != null);

    /// <summary>A find of a room by its spot, or null for any other spot.</summary>
    public RoomFind? FindHere(string room, string spot)
    {
        var (floor, index) = DungeonRun.Parse(room);
        return Finds(floor, index).FirstOrDefault(find => find.Id == spot);
    }

    /// <summary>The hidden finds of the room the party is in that nobody has looked for.</summary>
    public IEnumerable<(RoomFind Find, DungeonFindState State)> HiddenHere()
    {
        foreach (var find in Finds(_run.Floor, _run.Room))
            if (find.Kind == RoomFindKind.Search && FindState(find.Id) is { Looked: false, Done: false } state) yield return (find, state);
    }

    public Vector3 PlaceOf(RoomFind find) => PlaceOf(find, _run.Floor, _run.Room);

    private Vector3 PlaceOf(RoomFind find, int floor, int room) => find.PlaceIn(_run.Layout.Floors[floor].Rooms[room].Mirrored);

    /// <summary>Nobody searches a room while monsters stand in it.</summary>
    public bool IsOpen(string room, string spot)
    {
        var (floor, index) = DungeonRun.Parse(room);
        if (HazardHere(room, spot) is { } hazard) return IsOpen(hazard, floor, index);
        if (FindHere(room, spot) is not { } find) return true;
        if (_run.State(floor, index).Foes.Count > 0) return false;
        if (find.Kind == RoomFindKind.Look) return true;
        return StateOf(floor, index, spot) is { Done: false } state && (find.Kind != RoomFindKind.Search || state.Seen);
    }

    /// <summary>The finds taken, and the ones this dungeon left empty.</summary>
    public IReadOnlyCollection<string> UsedFinds(string room)
    {
        var (floor, index) = DungeonRun.Parse(room);
        return (Dressing(floor, index)?.Finds ?? Enumerable.Empty<RoomFind>())
            .Where(find => find.Kind != RoomFindKind.Look && StateOf(floor, index, find.Id) is null or { Done: true }).Select(find => find.Id).ToHashSet();
    }
}

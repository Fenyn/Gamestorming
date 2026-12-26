using Godot;
using Godot.Collections;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Terrain;

/// <summary>What one authored room holds beyond what its layout draws: scenery, lamps and things to find. The files are written by
/// tools/world/room_life/dress.py from its tables.</summary>
[GlobalClass]
public partial class RoomDressing : Resource
{
    private const string Folder = "res://assets/rooms/";

    [Export] public Array<RoomPieces> Pieces { get; set; } = new();
    [Export] public Array<RoomLamp> Lamps { get; set; } = new();
    [Export] public Array<RoomFind> Finds { get; set; } = new();

    /// <summary>Squares the random scatter leaves alone, in the room as it is written.</summary>
    [Export] public Array<Vector2I> Bare { get; set; } = new();

    /// <summary>Squares whose object is one of <see cref="Pieces"/>, so the theme's own look draws nothing there.</summary>
    [Export] public Array<Vector2I> Own { get; set; } = new();

    /// <summary>No random slime, bones, puddles or floor grates.</summary>
    [Export] public bool Tidy { get; set; }

    // Loading a dressing again while the garbage collector takes the last one can give one with empty finds.
    private static readonly System.Collections.Generic.Dictionary<string, RoomDressing?> Kept = new();

    /// <summary>The dressing of a room, or null for a room that has none.</summary>
    public static RoomDressing? For(string? roomId)
    {
        if (roomId == null) return null;
        if (Kept.TryGetValue(roomId, out var kept)) return kept;
        string path = $"{Folder}{roomId}.tres";
        return Kept[roomId] = ResourceLoader.Exists(path) ? ResourceLoader.Load<RoomDressing>(path) : null;
    }

    /// <summary>A square as it lies in a layout of the room.</summary>
    public static Vector2I Turned(Vector2I square, bool mirrored, int height) => mirrored ? new Vector2I(square.X, height - 1 - square.Y) : square;

    /// <summary>The square a find stands on in a layout of the room.</summary>
    public static PF2eVec SquareOf(RoomFind find, bool mirrored)
    {
        var at = find.PlaceIn(mirrored);
        return new PF2eVec(Mathf.FloorToInt(at.X), Mathf.FloorToInt(at.Z));
    }
}

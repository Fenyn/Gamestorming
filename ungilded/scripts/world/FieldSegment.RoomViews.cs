using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>Maps small enough to see whole: the camera holds on the room instead of following the party.</summary>
public partial class FieldSegment
{
    /// <summary>By screen id: the point the camera looks at, in the map's own metres (x, y up, z), and its distance (w).
    /// A map with no entry keeps the follow camera.</summary>
    [Export] public Godot.Collections.Dictionary<string, Vector4> RoomViews { get; set; } = new();

    /// <summary>The camera's pitch in a held room.</summary>
    [Export] public float RoomPitchDegrees { get; set; } = 36f;

    /// <summary>Give the camera the view of the room the party is in.</summary>
    private void SetRoomView()
    {
        if (RoomViews.TryGetValue(ActiveScreen, out var view) && _screens.TryGetValue(ActiveScreen, out var screen))
            Camera.HoldRoom(screen.ToGlobal(new Vector3(view.X, view.Y, view.Z)), view.W, RoomPitchDegrees, RoomBox(ActiveScreen));
        else Camera.ReleaseRoom();
    }

    /// <summary>A room's inside up to the top of its walls, in world metres: the zone of its landmark's <see cref="HouseCutaway"/>.
    /// Null for a map with no room view or no such zone.</summary>
    private Aabb? RoomBox(string id)
    {
        if (!RoomViews.ContainsKey(id) || !_screens.TryGetValue(id, out var screen)) return null;
        if (screen.FindChildren("*", nameof(Node3D), owned: false).OfType<HouseCutaway>().FirstOrDefault() is not { Zones.Length: > 0, Houses.Length: > 0 } walls) return null;
        var shape = (CollisionShape3D)walls.Zones[0].GetChild(0);
        var size = ((BoxShape3D)shape.Shape).Size with { Y = walls.Houses.Max(wall => wall.Size.Y) };
        var middle = shape.GlobalPosition with { Y = walls.GlobalPosition.Y + size.Y * 0.5f };
        return new Aabb(middle - size * 0.5f, size);
    }

    /// <summary>The dust of a floor that is one room stays between its walls.</summary>
    private void KeepDustIn()
    {
        if (_screens.Count == 1 && RoomBox(_screens.Keys.First()) is { } room) Stage.KeepMotesIn(room);
    }
}

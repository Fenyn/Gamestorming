using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>Maps small enough to see whole: the camera holds on the room instead of following the party.</summary>
public partial class FieldRooms
{
    /// <summary>Seconds the camera takes to turn to a newly entered room's start yaw.</summary>
    [Export] public float RoomTurnSeconds { get; set; } = 0.8f;

    /// <summary>The yaw the segment last turned the camera to. While the camera still holds it the
    /// player has not orbited, and entering a room turns the camera to that room's start yaw.</summary>
    private float _yawSet;

    /// <summary>Put the camera on the party just spawned, at the yaw its room starts with.</summary>
    internal void FollowParty(string screenId)
    {
        if (_party.Walker == null) return;
        Camera.Follow(_party.Walker, StartYawOf(screenId));
        _yawSet = Camera.Yaw;
        SetRoomView();
    }

    /// <summary>Turn to a newly entered room's start yaw, unless the player has orbited since the
    /// segment last set the yaw.</summary>
    internal void TurnForRoom(string screenId)
    {
        if (_party.Walker == null || !Camera.Following || !SameYaw(Camera.Yaw, _yawSet)) return;
        float yaw = StartYawOf(screenId);
        if (SameYaw(yaw, _yawSet)) return;
        Camera.TurnTo(yaw, RoomTurnSeconds);
        _yawSet = yaw;
    }

    /// <summary>Turn to <paramref name="yaw"/> at once, as after a climb.</summary>
    internal void TurnCamera(float yaw)
    {
        if (_party.Walker == null || !Camera.Following) return;
        Camera.TurnTo(yaw, 0);
        _yawSet = yaw;
    }

    private static bool SameYaw(float a, float b) => Mathf.Abs(Mathf.Wrap(a - b, -180f, 180f)) < YawTolerance;

    /// <summary>Degrees within which two yaws count as the same.</summary>
    private const float YawTolerance = 0.01f;

    /// <summary>By screen id: the point the camera looks at, in the map's own metres (x, y up, z), and its distance (w).
    /// A map with no entry keeps the follow camera.</summary>
    [Export] public Godot.Collections.Dictionary<string, Vector4> RoomViews { get; set; } = new();

    /// <summary>The camera's pitch in a held room.</summary>
    [Export] public float RoomPitchDegrees { get; set; } = 36f;

    /// <summary>By screen id, for a room the party always enters to the same picture: yaw (x), pitch (y) and field of view (z) in
    /// degrees, and the metres the view starts from (w).
    /// The rotate keys step from this yaw. A room with no entry starts at its screen's yaw, <see cref="RoomPitchDegrees"/>,
    /// the camera's own field of view and the distance in <see cref="RoomViews"/>.</summary>
    [Export] public Godot.Collections.Dictionary<string, Vector4> RoomStarts { get; set; } = new();

    /// <summary>By screen id, for a room shown closer than whole: where the point the camera looks at may move to keep the party in
    /// the picture, in the map's own metres (least x, least z, most x, most z). The camera does not back off to show such a room whole.
    /// A room with no entry keeps its point.</summary>
    [Export] public Godot.Collections.Dictionary<string, Vector4> RoomDrifts { get; set; } = new();

    /// <summary>The closest the wheel may come in a room of <see cref="RoomDrifts"/>, in metres.</summary>
    [Export] public float DriftNearest { get; set; } = 5f;

    internal float StartYawOf(string screenId) =>
        RoomStarts.TryGetValue(screenId, out var start) ? start.X : _floor.Plan.Screens[screenId].StartYaw;

    /// <summary>Give the camera the view of the room the party is in.</summary>
    internal void SetRoomView()
    {
        if (!RoomViews.TryGetValue(_floor.ActiveScreen, out var view) || !_floor.Screens.TryGetValue(_floor.ActiveScreen, out var screen))
        {
            Camera.ReleaseRoom();
            return;
        }
        var at = screen.ToGlobal(new Vector3(view.X, view.Y, view.Z));
        bool drifts = RoomDrifts.TryGetValue(_floor.ActiveScreen, out var drift);
        var box = drifts ? null : RoomBox(_floor.ActiveScreen);
        if (RoomStarts.TryGetValue(_floor.ActiveScreen, out var start)) Camera.HoldRoom(at, view.W, start.Y, box, start.W, start.Z);
        else Camera.HoldRoom(at, view.W, RoomPitchDegrees, box);
        if (!drifts) return;
        var least = screen.ToGlobal(new Vector3(drift.X, 0f, drift.Y));
        Camera.DriftInRoom(new Rect2(least.X, least.Z, drift.Z - drift.X, drift.W - drift.Y), DriftNearest);
    }

    /// <summary>A room's inside up to the top of its walls, in world metres: the zone of its landmark's <see cref="HouseCutaway"/>.
    /// Null for a map with no room view or no such zone.</summary>
    private Aabb? RoomBox(string id)
    {
        if (!RoomViews.ContainsKey(id) || !_floor.Screens.TryGetValue(id, out var screen)) return null;
        if (screen.FindChildren("*", nameof(Node3D), owned: false).OfType<HouseCutaway>().FirstOrDefault() is not { Zones.Length: > 0, Houses.Length: > 0 } walls) return null;
        var shape = (CollisionShape3D)walls.Zones[0].GetChild(0);
        var size = ((BoxShape3D)shape.Shape).Size with { Y = walls.Houses.Max(wall => wall.Size.Y) };
        var middle = shape.GlobalPosition with { Y = walls.GlobalPosition.Y + size.Y * 0.5f };
        return new Aabb(middle - size * 0.5f, size);
    }

    /// <summary>The dust of a floor that is one room stays between its walls.</summary>
    internal void KeepDustIn()
    {
        if (_floor.Screens.Count == 1 && RoomBox(_floor.Screens.Keys.First()) is { } room) Stage.KeepMotesIn(room);
    }
}

using Godot;

namespace Ungilded.Combat;

/// <summary>
/// A held room shown from so close that it does not fit the picture: the pivot rests on the room's point and gives way only
/// as far as it must to keep the party inside the middle of the picture, never out of the room's bounds for it.
/// </summary>
public partial class OrbitCameraRig
{
    /// <summary>How far the party may walk from the room's point before the pivot moves, sideways (x) and in depth (y), as a share of the camera's distance.</summary>
    [Export] public Vector2 DriftFree { get; set; } = new(0.35f, 0.28f);

    /// <summary>Seconds for the pivot to close half its distance to where the party draws it in a held room.</summary>
    [Export] public float DriftHalfLifeSeconds { get; set; } = 0.35f;

    /// <summary>Metres the bounds widen on each side for every metre the wheel comes closer than the room's start.</summary>
    [Export] public float DriftWiden { get; set; } = 0.55f;

    private Rect2? _drift;
    private float _driftFrom;

    /// <summary>Let the held room's pivot move with the party. Call it after <see cref="HoldRoom"/>, which ends it.</summary>
    /// <param name="bounds">Where the pivot may be from the start distance, in world x and z.</param>
    /// <param name="nearest">The closest the wheel may come, in metres.</param>
    public void DriftInRoom(Rect2 bounds, float nearest)
    {
        if (!HoldsRoom) return;
        _drift = bounds;
        _driftFrom = _distance;
        _roomNearest = Mathf.Min(_roomNearest, nearest);
        SnapToFollowTarget();
    }

    private float PivotHalfLife => HoldsRoom && _drift != null ? DriftHalfLifeSeconds : FollowHalfLifeSeconds;

    /// <summary>Where the pivot belongs in a room held on <paramref name="room"/> with the party at <paramref name="party"/>.</summary>
    private Vector3 RoomPivot(Vector3 room, Vector3 party)
    {
        if (_drift is not { } bounds) return room;
        // A talk's own distance does not count: the pivot must not wander while the view goes in and comes back.
        bool talks = DialogueFramed || _goesBack && _distanceTween?.IsValid() == true;
        float distance = talks ? _distanceBeforeDialogue : _distance;
        // Closer than the start the party fills more of the picture, so it gets less room to stray.
        var free = DriftFree * distance * Mathf.Min(1f, distance / _driftFrom);
        bounds = bounds.Grow(Mathf.Max(0f, _driftFrom - distance) * DriftWiden);
        float yaw = Mathf.DegToRad(_yaw);
        var right = new Vector2(Mathf.Cos(yaw), -Mathf.Sin(yaw));
        var near = new Vector2(Mathf.Sin(yaw), Mathf.Cos(yaw));
        var home = new Vector2(room.X, room.Z);
        var off = new Vector2(party.X, party.Z) - home;
        var at = home + right * Beyond(off.Dot(right), free.X) + near * Beyond(off.Dot(near), free.Y);
        return new Vector3(Mathf.Clamp(at.X, bounds.Position.X, bounds.End.X), room.Y, Mathf.Clamp(at.Y, bounds.Position.Y, bounds.End.Y));
    }

    private static float Beyond(float value, float free) => value - Mathf.Clamp(value, -free, free);
}

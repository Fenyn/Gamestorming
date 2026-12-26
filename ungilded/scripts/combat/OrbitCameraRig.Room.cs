using Godot;
using Ungilded.Settings;

namespace Ungilded.Combat;

/// <summary>
/// A view held on a small room while following: the pivot stays on one point of the room instead of
/// moving with the party. <see cref="HoldRoom"/> sets it at once, for a caller that enters the room
/// behind a fade, and <see cref="ReleaseRoom"/> goes back to the follow pose. Turning still works.
/// The wheel moves the camera within <see cref="RoomZoomShare"/> of the room's distance, and the
/// remembered zoom of <see cref="FollowSlot"/> stays as it was. A dialogue keeps the room's distance. In a window too narrow
/// for the room, or from a side it is longer on, the camera stands farther off.
/// </summary>
public partial class OrbitCameraRig
{
    /// <summary>How far the wheel may move the camera in or out of a held room, as a share of the room's distance.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float RoomZoomShare { get; set; } = 0.25f;

    /// <summary>The share of the window's height and width a held room may fill before the camera backs off.</summary>
    [Export(PropertyHint.Range, "0.5,1,0.01")] public float RoomScreenShare { get; set; } = 0.96f;

    /// <summary>In place of <see cref="DialogueComposeShift"/> in a held room.</summary>
    [Export] public Vector2 RoomDialogueShift { get; set; } = new(0f, -0.14f);

    private Vector3? _room;
    private Aabb? _roomBox;
    private float _roomDistance;

    /// <summary>True while the pivot stays on a room.</summary>
    public bool HoldsRoom => _room != null;

    /// <summary>Hold the pivot on <paramref name="at"/> from <paramref name="distance"/> metres and
    /// <paramref name="pitchDegrees"/> up. Only while following.</summary>
    /// <param name="box">The room, which must stay in the picture whole. Null checks nothing.</param>
    public void HoldRoom(Vector3 at, float distance, float pitchDegrees, Aabb? box = null)
    {
        if (!Following) return;
        DropDialogue();
        _distanceTween?.Kill();
        _room = at;
        _roomBox = box;
        _distance = _roomDistance = distance;
        _pitch = Mathf.Clamp(pitchDegrees, PitchMinDegrees, PitchMaxDegrees);
        SnapToFollowTarget();
    }

    /// <summary>Follow the party again, at the zoom and pitch of the open field.</summary>
    public void ReleaseRoom()
    {
        if (_room == null) return;
        _room = null;
        _roomBox = null;
        if (!Following) return;
        DropDialogue();
        _distanceTween?.Kill();
        _distance = Mathf.Clamp(ViewPreferences.TryGetCameraDistance(FollowSlot, out float stored) ? stored : FollowDistance, ZoomMin, ZoomMax);
        _pitch = Mathf.Clamp(FollowPitchDegrees, PitchMinDegrees, PitchMaxDegrees);
        SnapToFollowTarget();
    }

    /// <summary>How many times its distance the camera must stand off for the whole room to show. 1 where it does already.</summary>
    private float RoomFit()
    {
        if (_room is not { } at || _roomBox is not { } box || _camera == null) return 1f;
        var window = _camera.GetViewport().GetVisibleRect().Size;
        if (window.X <= 0f || window.Y <= 0f) return 1f;
        float up = Mathf.Tan(Mathf.DegToRad(_camera.Fov) * 0.5f) * RoomScreenShare;
        float side = up * window.X / window.Y;
        float yaw = Mathf.DegToRad(_yaw), pitch = Mathf.DegToRad(_pitch);
        var back = new Vector3(Mathf.Sin(yaw) * Mathf.Cos(pitch), Mathf.Sin(pitch), Mathf.Cos(yaw) * Mathf.Cos(pitch));
        var right = new Vector3(Mathf.Cos(yaw), 0f, -Mathf.Sin(yaw));
        var top = back.Cross(right);
        float needed = 0f;
        for (int i = 0; i < 8; i++)
        {
            var corner = box.GetEndpoint(i) - at;
            needed = Mathf.Max(needed, corner.Dot(back) + Mathf.Max(Mathf.Abs(corner.Dot(right)) / side, Mathf.Abs(corner.Dot(top)) / up));
        }
        return Mathf.Max(1f, needed / _roomDistance);
    }

    /// <summary>The wheel in a held room. False when no room is held.</summary>
    private bool ZoomRoom(float delta)
    {
        if (_room == null) return false;
        _distance = Mathf.Clamp(_distance + delta, _roomDistance * (1f - RoomZoomShare), _roomDistance * (1f + RoomZoomShare));
        UpdateCameraPose();
        return true;
    }
}

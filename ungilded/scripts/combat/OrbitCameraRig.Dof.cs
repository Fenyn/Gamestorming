using Godot;

namespace Ungilded.Combat;

/// <summary>
/// Tilt-shift depth of field: keeps the look scene's blur band on <see cref="FocusPoint"/>. At the
/// rig's pitch and narrow field of view, screen height maps closely to depth, so a near and a far
/// blur around the focus depth soften the top and bottom of the frame. The band widens with the
/// camera distance so both teams stay sharp in a planning view, and the overview turns blur off.
/// The blur amount and transitions are authored on the look scene's CameraAttributesPractical; the
/// rig only moves the two distances.
/// </summary>
public partial class OrbitCameraRig
{
    /// <summary>Smallest distance, metres, between the focus depth and either blur edge.</summary>
    [Export] public float DofNearOffset { get; set; } = 1.5f;

    [Export] public float DofFarOffset { get; set; } = 1.5f;

    /// <summary>Blur edge distance as a fraction of the focus depth, when that is wider than the offsets.</summary>
    [Export] public float DofDepthFraction { get; set; } = 0.14f;

    /// <summary>Seconds the focus depth takes to follow a new focus point.</summary>
    [Export] public float DofFollowSeconds { get; set; } = 0.35f;

    /// <summary>Distance pushed to both blur edges while blur is off; past any camera range.</summary>
    [Export] public float DofOffDistance { get; set; } = 10000f;

    private float _dofDepth = -1f;

    /// <summary>The ground, in world metres, that stays in focus with its figures and their name plates at any angle and zoom.
    /// Null keeps only the band round <see cref="FocusPoint"/>.</summary>
    public Aabb? KeepSharp { get; set; }

    /// <summary>Metres over the ground a figure and its plate reach, and metres of slack on the near side for a plate at its feet.</summary>
    private const float SharpHeight = 3f, SharpSlack = 1f;

    /// <summary>The most metres past the far edge that stay sharp. A plate leaves no depth, so it blurs with the ground behind it.</summary>
    private const float SharpPast = 8f;

    private void UpdateDof(double delta)
    {
        if (!_camera.Current) return;
        if (GetViewport().FindWorld3D()?.CameraAttributes is not CameraAttributesPractical attributes) return;

        if (InOverview)
        {
            attributes.DofBlurNearDistance = 0f;
            attributes.DofBlurFarDistance = DofOffDistance;
            return;
        }

        float depth = (FocusPoint - _camera.GlobalPosition).Dot(-_camera.GlobalBasis.Z);
        _dofDepth = _dofDepth < 0f || DofFollowSeconds <= 0f
            ? depth
            : Mathf.Lerp(_dofDepth, depth, Mathf.Min(1f, (float)delta / DofFollowSeconds));
        float band = DofDepthFraction * _dofDepth;
        float near = _dofDepth - Mathf.Max(DofNearOffset, band), far = _dofDepth + Mathf.Max(DofFarOffset, band);
        if (KeepSharp is { } ground)
        {
            var (least, most) = SharpDepths(ground);
            (near, far) = (Mathf.Min(near, least), Mathf.Max(far, most));
        }
        attributes.DofBlurNearDistance = Mathf.Max(0.1f, near);
        attributes.DofBlurFarDistance = far;
    }

    /// <summary>Depth from the camera of the nearest and farthest things to keep sharp on <paramref name="ground"/>.</summary>
    private (float Near, float Far) SharpDepths(Aabb ground)
    {
        var eye = _camera.GlobalPosition;
        var ahead = -_camera.GlobalBasis.Z;
        float near = float.MaxValue, far = float.MinValue;
        var air = ground with { Size = ground.Size + Vector3.Up * SharpHeight };
        for (int i = 0; i < 8; i++)
        {
            var ray = air.GetEndpoint(i) - eye;
            float depth = ray.Dot(ahead);
            near = Mathf.Min(near, depth - SharpSlack);
            // Where the eye ray over a head at the far edge meets the ground.
            float past = ray.Y < -0.01f ? depth * Mathf.Max(1f, (ground.Position.Y - eye.Y) / ray.Y) : float.MaxValue;
            far = Mathf.Max(far, Mathf.Min(past, depth + SharpPast));
        }
        return (near, far);
    }
}

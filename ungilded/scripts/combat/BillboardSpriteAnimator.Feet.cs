using Godot;

namespace Ungilded.Combat;

/// <summary>A place whose figures stand on their feet from every camera angle.</summary>
public interface IStandsFigures
{
    /// <summary>1 stands them on their feet, and 0 turns them round their middle, as a fight and a staged scene draw them.</summary>
    float FeetShare { get; }
}

public partial class BillboardSpriteAnimator
{
    /// <summary>The shader's shift of the drawing in its own plane, metres, so that the shadow and the light stay with the body.</summary>
    private static readonly StringName ShiftParameter = "drawn_shift";

    /// <summary>Pixels the feet may be off before the drawing moves.</summary>
    private const float ShiftSlack = 0.05f;

    private IStandsFigures? _standsIn;
    private bool _soughtPlace;
    private Vector2 _feetShift;

    private IStandsFigures? Place()
    {
        if (_soughtPlace) return _standsIn;
        _soughtPlace = true;
        for (Node? at = GetParent(); at != null && _standsIn == null; at = at.GetParent()) _standsIn = at as IStandsFigures;
        return _standsIn;
    }

    /// <summary>The quad faces the camera round its middle, so from above its lower edge shows short of the point the body stands on.
    /// Move the drawing in its own plane until its feet cover that point.</summary>
    private void StandOnFeet()
    {
        if (Place() is not { } place || GetViewport()?.GetCamera3D() is not { } camera) return;
        var shift = Vector2.Zero;
        if (place.FeetShare > 0f)
        {
            float up = Position.Y * GlobalBasis.Y.Length();
            var view = camera.GlobalTransform.AffineInverse();
            Vector3 middle = view * GlobalPosition, feet = view * (GlobalPosition + Vector3.Down * up);
            if (middle.Z > -0.1f || feet.Z > -0.1f) return;
            var seen = feet * (middle.Z / feet.Z) - middle;
            shift = new Vector2(seen.X, seen.Y + up) * (place.FeetShare / (PixelSize * Mathf.Max(GlobalBasis.Y.Length(), 0.01f)));
        }
        if (shift.DistanceTo(_feetShift) < ShiftSlack) return;
        _feetShift = shift;
        SetLit(ShiftParameter, shift * PixelSize);
        ApplyGroundAnchor();
    }
}

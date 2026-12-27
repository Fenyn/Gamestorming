using Godot;

namespace Ungilded.Combat;

public partial class UnitVisual3D
{
    /// <summary>Visible body contact in world space, including sprite movement and altitude.</summary>
    public Vector3 BodyEffectWorldPosition(Camera3D camera, float heightFraction, float clearance)
    {
        var axis = ToGlobal(Vector3.Up * (LiftMetres + HpBarHeight * heightFraction));
        var toward = camera.GlobalBasis.Z.Normalized();
        return _sprite.OnBody(Presentation.BillboardContact.Position(axis, _sprite.GlobalPosition, toward, 0f)) + toward * (clearance * GlobalBasis.Y.Length());
    }
}

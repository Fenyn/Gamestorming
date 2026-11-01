using Godot;

namespace Ungilded.Combat;

public partial class UnitVisual3D
{
    /// <summary>Visible body contact in world space, including sprite movement and altitude.</summary>
    public Vector3 BodyEffectWorldPosition(Camera3D camera, float heightFraction, float clearance)
    {
        var axis = ToGlobal(Vector3.Up * (LiftMetres + HpBarHeight * heightFraction));
        return Presentation.BillboardContact.Position(axis, _sprite.GlobalPosition, camera.GlobalBasis.Z,
            clearance * GlobalBasis.Y.Length());
    }
}

using System.Collections.Generic;
using Godot;

namespace Ungilded.Combat;

/// <summary>What the study of a creature asks of the two units in it.</summary>
public partial class UnitVisual3D
{
    public Sprite3D StudyBody => _sprite;
    public IReadOnlyList<SpriteRow> StudyRows => _sprite.Rows;

    public bool Fallen => _dead;

    /// <summary>Turn to a unit, unless they share one place.</summary>
    public void FaceUnit(UnitVisual3D other)
    {
        var way = new Vector2(other.GlobalPosition.X - GlobalPosition.X, other.GlobalPosition.Z - GlobalPosition.Z);
        if (!_dead && way.LengthSquared() > 0.0001f) Facing = way.Normalized();
    }

    /// <summary>See <see cref="BillboardSpriteAnimator.BeginRear"/>.</summary>
    public bool BeginRear() => !_dead && !_walking && _sprite.BeginRear();
    public void RearTo(float share) => _sprite.RearTo(share);
    public void EndRear() => _sprite.EndRear();
}

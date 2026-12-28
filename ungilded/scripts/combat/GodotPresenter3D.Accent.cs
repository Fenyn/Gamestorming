using Godot;
using PF2e.Core;
using Ungilded.Fx;

namespace Ungilded.Combat;

/// <summary>The mark of a bite, claw or horn: teeth that close, or a short swing trail.</summary>
public partial class GodotPresenter3D
{
    /// <summary>How far from the middle of the struck body the mark lies on its attacker's side, as a share of the body's squares.</summary>
    private const float AccentSideShare = 0.2f;
    /// <summary>The same for a miss: at the edge of its squares, in the space the body leaned out of.</summary>
    private const float MissSideShare = 0.5f;
    /// <summary>The lowest and highest part of the struck body a mark lands on.</summary>
    private const float LowestAccent = 0.25f, HighestAccent = 0.65f;

    /// <summary>Motion accent at contact, on the body of the one struck at, or beside it on a miss; damage sparks remain a separate hit-only effect.</summary>
    private void PlayAttackAccent(UnitVisual3D by, ICharacter? target, bool missed)
    {
        if (!GodotObject.IsInstanceValid(by) || by.AttackEffect == null || !GodotObject.IsInstanceValid(_popupLayer)
            || !TryGet(target, out var struck) || _popupLayer.GetViewport()?.GetCamera3D() is not { } camera) return;
        var accent = by.AttackEffect.Instantiate<AttackAccent>();
        accent.Direction = HorizontalDirection(by.Character, target);
        SpawnFx(accent, by, _popupLayer.ToLocal(AccentPlace(camera, by, struck, accent, missed)));
    }

    /// <summary>The world point where a blow meets a body: as high as the attacker's jaws reach, and on the side it comes from.</summary>
    private static Vector3 AccentPlace(Camera3D camera, UnitVisual3D by, UnitVisual3D struck, AttackAccent accent, bool missed)
    {
        float jaws = by.GlobalPosition.Y + by.LiftMetres + by.HpBarHeight * accent.HeightFraction;
        float body = struck.GlowBodyHeight;
        float height = Mathf.Clamp(jaws - struck.GlobalPosition.Y - struck.LiftMetres, body * LowestAccent, body * HighestAccent);
        var right = camera.GlobalBasis.X.Normalized();
        // A blow from straight in front of or behind the body meets its middle, but a miss always closes beside it.
        float from = -accent.Direction.Dot(right);
        float side = struck.Character.TileWidth * (missed ? (from < 0 ? -MissSideShare : MissSideShare) : from * AccentSideShare);
        return struck.BodyEffectWorldPosition(camera, height / struck.HpBarHeight, SpellContactClearance * UnitSizeFactor(struck)) + right * side;
    }
}

using Godot;
using Ungilded.Data;

namespace Ungilded.Combat;

/// <summary>Where on the drawn body a breath, a shout or a spell leaves it.</summary>
public partial class BillboardSpriteAnimator
{
    /// <summary>Metres the point stands in front of the picture, so the body does not hide what starts there.</summary>
    private const float SourceClearance = 0.12f;

    /// <summary>World point of the mouth, or of the casting hand, in the frame on screen. An ability's own clip names its own
    /// point. Null when the art marks none.</summary>
    /// <param name="gathering">The place where the light gathers before the spell leaves.</param>
    public Vector3? SourcePoint(bool mouth, bool gathering = false)
    {
        if (_isHero || Lying != LyingPose.None || _enemyDefinition is not { } art || ResolveCamera() is not { } camera) return null;
        // A body told to turn in this same frame is drawn turned, so its mouth is already on the new side.
        if (!TurnHeld) ApplyFacing();
        StringName shown = _enemyAnimation.Animation;
        Vector2I pixel;
        if (_enemyActing && _actionClip is { } clip && clip.ReleasePixel != Vector2I.Zero && clip.Animation == shown) pixel = gathering && clip.GatherPixel != Vector2I.Zero ? clip.GatherPixel : clip.ReleasePixel;
        else
        {
            pixel = mouth ? art.MouthPixel : shown == art.IdleAnimation && art.CastPixel != Vector2I.Zero ? art.CastPixel : HandPixel ?? art.CastPixel;
            if (pixel == Vector2I.Zero) return null;
            pixel.X += art.LeftPixels(shown);
        }
        return PixelPoint(pixel) is { } drawn && OnBody(drawn) is var point ? point + (camera.GlobalPosition - point).Normalized() * SourceClearance : null;
    }

    /// <summary>True while the picture stays on its side whatever <see cref="Facing"/> says, as in <see cref="_Process"/>.</summary>
    private bool TurnHeld => Frozen || StopsForBlow || _moveClip != "" && !_moving && !_enemyActing;
}

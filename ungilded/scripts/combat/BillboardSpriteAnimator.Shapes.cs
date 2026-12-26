using Godot;
using Ungilded.Data;

namespace Ungilded.Combat;

public partial class BillboardSpriteAnimator
{
    /// <summary>Play half of a change of shape and return how long all of it takes.</summary>
    /// <param name="prefix"><see cref="EnemyActionClip.IntoPrefix"/> or <see cref="EnemyActionClip.OutOfPrefix"/>.</param>
    /// <param name="other">The sprite folder at the other end of the change.</param>
    /// <returns>False when the art has none.</returns>
    public bool PlayShapeClip(string prefix, string other, out float seconds)
    {
        seconds = 0;
        if (!PlayActionClip(out _, prefix + other.GetFile()) || _enemyDefinition?.Frames is not { } frames || _actionClip is not { } clip) return false;
        for (int i = 0; i < frames.GetFrameCount(clip.Animation); i++) seconds += frames.GetFrameDuration(clip.Animation, i);
        seconds /= (float)frames.GetAnimationSpeed(clip.Animation);
        return true;
    }
}

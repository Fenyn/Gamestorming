using Godot;

namespace Ungilded.Combat;

public partial class BillboardSpriteAnimator
{
    /// <summary>A strike, throw or hurt clip is playing. It outranks the idle and move clips until it ends.</summary>
    private bool _enemyActing;
    private double _hurtSpeed = 1;
    public PackedScene? AttackEffect => _enemyDefinition?.AttackEffect;

    /// <summary>Start the configured strike and return the time to its contact frame.</summary>
    public bool PlayAttack(out float impactDelay)
    {
        impactDelay = 0;
        if (Frozen) return false;
        if (_isHero)
        {
            if (!PlaySwing()) return false;
            impactDelay = SwingImpactDelay;
            return true;
        }
        return _enemyDefinition is { } definition
            && PlayStrike(definition.AttackAnimation, definition.AttackImpactFrame, out impactDelay);
    }

    /// <summary>Start the authored throw and return the time to the frame the flask leaves the hand.</summary>
    /// <returns>False when the art has no throw, so the caller can play the attack.</returns>
    public bool PlayThrow(out float releaseDelay)
    {
        releaseDelay = 0;
        return !_isHero && !Frozen && _enemyDefinition is { } definition
            && PlayStrike(definition.ThrowAnimation, definition.ThrowReleaseFrame, out releaseDelay);
    }

    /// <summary>World point where the flask leaves the drawn hand, or null when the art has no throw or no
    /// camera draws it. The sprite is a full billboard, so the point lies in the camera's plane.</summary>
    public Vector3? ThrowReleasePoint
    {
        get
        {
            if (_isHero || _enemyDefinition is not { Frames: { } frames } definition || Texture == null
                || !IsStrike(frames, definition.ThrowAnimation, definition.ThrowReleaseFrame)
                || ResolveCamera() is not { } camera) return null;
            var pixel = definition.ThrowReleasePixel;
            int column = FlipH ? Texture.GetWidth() - 1 - pixel.X : pixel.X;
            var basis = camera.GlobalBasis.Orthonormalized();
            return GlobalPosition + PixelSize * (basis.X * (column + 0.5f - Texture.GetWidth() * 0.5f + Offset.X)
                + basis.Y * (Texture.GetHeight() * 0.5f - pixel.Y - 0.5f + Offset.Y));
        }
    }

    private static bool IsStrike(SpriteFrames frames, StringName name, int keyFrame)
        => frames.HasAnimation(name) && !frames.GetAnimationLoop(name) && frames.GetAnimationSpeed(name) > 0
            && keyFrame >= 0 && keyFrame < frames.GetFrameCount(name);

    /// <summary>Play a non-looping clip from its start and return the time to <paramref name="keyFrame"/>.</summary>
    private bool PlayStrike(StringName name, int keyFrame, out float delay)
    {
        delay = 0;
        if (_enemyDefinition?.Frames is not { } frames || !IsStrike(frames, name, keyFrame)) return false;
        double holds = 0;
        for (int i = 0; i < keyFrame; i++) holds += frames.GetFrameDuration(name, i);
        delay = (float)(holds / frames.GetAnimationSpeed(name));
        // A new strike restarts its wind-up, even if the previous recovery is still playing.
        _hurtSpeed = 1;
        _enemyActing = _enemyAnimation.Play(frames, name);
        Texture = _enemyAnimation.Texture;
        return _enemyActing;
    }

    /// <summary>Start the authored hurt clip at <paramref name="pace"/> times its length, then return to
    /// the idle or move clip. A second hit restarts it.</summary>
    /// <returns>False when the art has no hurt clip, so the caller can shake the sprite.</returns>
    public bool PlayHurt(float pace = 1f)
    {
        if (_isHero || Frozen || pace <= 0 || _enemyDefinition is not { Frames: { } frames } definition) return false;
        var name = definition.HurtAnimation;
        if (!frames.HasAnimation(name) || frames.GetAnimationLoop(name) || frames.GetAnimationSpeed(name) <= 0
            || !_enemyAnimation.Play(frames, name)) return false;
        _hurtSpeed = 1 / pace;
        _enemyActing = true;
        Texture = _enemyAnimation.Texture;
        return true;
    }
}

using Godot;
using Ungilded.Combat;

namespace Ungilded.Story.Cutscene;

/// <summary>A walk of <paramref name="Metres"/> at <paramref name="Speed"/> metres a second that gets up to speed and slows down
/// again over <paramref name="Ease"/> seconds each, less on a short way.</summary>
public readonly record struct WalkPace(float Metres, float Speed, float Ease)
{
    /// <summary>The share of the speed it starts and ends with: a first step has a length.</summary>
    private const float Least = 0.3f;

    /// <summary>For a gait that drags: the share of its speed it loses and gains again, <see cref="Hitches"/> times on the way.</summary>
    public float Hitch { get; init; }
    public int Hitches { get; init; }

    private float Turn => Mathf.Tau * Hitches / Mathf.Max(Seconds, 0.001f);

    private float Dragged(float t) => Hitches > 0 ? t - Hitch / Turn * Mathf.Sin(Turn * t) : t;

    private float Ramp => Mathf.Min(Ease, Metres / (Speed * (1f + Least)));

    public float Seconds => 2f * Ramp + (Metres - Speed * Ramp * (1f + Least)) / Speed;

    /// <summary>The share of the speed after <paramref name="t"/> seconds.</summary>
    public float ShareAt(float t)
    {
        float own = Hitches > 0 ? 1f - Hitch * Mathf.Cos(Turn * t) : 1f;
        t = Dragged(t);
        return own * Mathf.Lerp(Least, 1f, Mathf.Clamp(Mathf.Min(t, Seconds - t) / Mathf.Max(Ramp, 0.001f), 0f, 1f));
    }

    /// <summary>Metres covered after <paramref name="t"/> seconds.</summary>
    public float MetresAt(float t)
    {
        t = Mathf.Clamp(Dragged(t), 0f, Seconds);
        if (t > Seconds - Ramp) return Metres - Start(Seconds - t);
        return t < Ramp ? Start(t) : Start(Ramp) + Speed * (t - Ramp);
    }

    private float Start(float t) => Speed * (Least * t + (1f - Least) * t * t / (2f * Mathf.Max(Ramp, 0.001f)));

    /// <summary>What to play a walk clip at, about <paramref name="rate"/>, to start on picture <paramref name="startsOn"/> and end on <paramref name="endsOn"/>.</summary>
    public float FitFrom(SpriteFrames? frames, StringName clip, int startsOn, int endsOn, float rate)
    {
        float loop = BillboardSpriteAnimator.ClipSeconds(frames, clip), plays = Seconds;
        // A clip that plays once has its own length.
        if (loop <= 0f || plays <= 0f || !frames!.GetAnimationLoop(clip)) return rate;
        float ahead = Mathf.PosMod((BillboardSpriteAnimator.ClipSeconds(frames, clip, endsOn) + BillboardSpriteAnimator.ClipSeconds(frames, clip, endsOn + 1)) * 0.5f
            - BillboardSpriteAnimator.ClipSeconds(frames, clip, startsOn), loop);
        return Steps(plays * rate, ahead, loop) / plays;
    }

    /// <summary><paramref name="ahead"/> and as many whole <paramref name="loop"/>s as come nearest to <paramref name="natural"/>, in proportion.</summary>
    public static float Steps(float natural, float ahead, float loop)
    {
        float less = ahead + loop * Mathf.Max(0f, Mathf.Floor((natural - ahead) / loop)), more = less + loop;
        return less > 0f && natural / less <= more / natural ? less : more;
    }

    /// <summary>What to play a walk clip at, about <paramref name="rate"/>, and the picture to start on, so that the walk ends on
    /// picture <paramref name="endsOn"/>. It starts on <paramref name="startsOn"/> where the feet can keep up with the ground that way.</summary>
    public (float Rate, int From) Fit(SpriteFrames? frames, StringName clip, int startsOn, int endsOn, float rate)
    {
        float loop = BillboardSpriteAnimator.ClipSeconds(frames, clip);
        float plays = Metres / Speed;
        if (loop <= 0f || plays * rate <= 0f || endsOn < 0) return (rate, 0);
        float start = BillboardSpriteAnimator.ClipSeconds(frames, clip, startsOn);
        float end = (BillboardSpriteAnimator.ClipSeconds(frames, clip, endsOn) + BillboardSpriteAnimator.ClipSeconds(frames, clip, endsOn + 1)) * 0.5f;
        float loops = Mathf.Max(0f, Mathf.Round((plays * rate + start - end) / loop));
        float fitted = Mathf.Clamp((loops * loop + end - start) / plays, rate * 0.8f, rate * 1.25f);
        float from = Mathf.PosMod(end - plays * fitted + 0.001f, loop);
        int picture = 0;
        while (picture + 1 < frames!.GetFrameCount(clip) && BillboardSpriteAnimator.ClipSeconds(frames, clip, picture + 1) <= from) picture++;
        return (fitted, picture);
    }
}

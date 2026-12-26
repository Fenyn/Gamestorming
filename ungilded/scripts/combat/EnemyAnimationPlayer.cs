using Godot;

namespace Ungilded.Combat;

/// <summary>Plays SpriteFrames on the existing Sprite3D without changing its effects interface.</summary>
public sealed class EnemyAnimationPlayer
{
    private SpriteFrames? _frames;
    private double _elapsed;
    private double _cycleDuration;
    public StringName Animation { get; private set; } = "";
    public int FrameIndex { get; private set; }
    public bool Playing { get; private set; }

    /// <summary>Seconds of the clip played before the picture now shown, and of that picture.</summary>
    public float At => BillboardSpriteAnimator.ClipSeconds(_frames, Animation, FrameIndex)
        + (_frames?.HasAnimation(Animation) == true ? (float)(_elapsed / Mathf.Max(0.001, _frames.GetAnimationSpeed(Animation))) : 0f);

    /// <summary>The clip runs from its last frame to its first.</summary>
    public bool Backwards { get; set; }
    public Texture2D? Texture => _frames?.GetFrameTexture(Animation, FrameIndex);

    public bool Play(SpriteFrames? frames, StringName name)
    {
        if (frames == null || !frames.HasAnimation(name) || frames.GetFrameCount(name) == 0)
            return false;
        _frames = frames;
        Animation = name;
        FrameIndex = 0;
        _elapsed = 0;
        _cycleDuration = 0;
        for (int i = 0; i < frames.GetFrameCount(name); i++)
            _cycleDuration += frames.GetFrameDuration(name, i);
        Playing = true;
        return true;
    }

    /// <summary>Go to a frame of the clip now playing, and with <paramref name="still"/> stop there.</summary>
    public void SkipTo(int frame, bool still)
    {
        if (_frames == null) return;
        FrameIndex = Mathf.Clamp(frame, 0, _frames.GetFrameCount(Animation) - 1);
        _elapsed = 0;
        Playing = !still;
    }

    /// <summary>Continue at the same moment of <paramref name="name"/>, the same motion drawn from
    /// another side. A clip of another length starts from its first frame.</summary>
    public bool Turn(StringName name)
    {
        int frame = FrameIndex;
        double elapsed = _elapsed;
        int count = _frames?.HasAnimation(Animation) == true ? _frames.GetFrameCount(Animation) : 0;
        if (!Play(_frames, name)) return false;
        if (_frames!.GetFrameCount(name) != count) return true;
        FrameIndex = frame;
        _elapsed = elapsed;
        return true;
    }

    /// <summary>Go on with the same clip at the same moment, drawn from another set of pages.</summary>
    public bool Swap(SpriteFrames? frames)
    {
        if (frames == null || frames == _frames || !frames.HasAnimation(Animation)
            || frames.GetFrameCount(Animation) != _frames?.GetFrameCount(Animation)) return false;
        _frames = frames;
        return true;
    }

    public void Clear()
    {
        _frames = null;
        Animation = "";
        Playing = false;
        FrameIndex = 0;
        _elapsed = 0;
    }

    public void Tick(double delta)
    {
        if (!Playing || _frames == null || delta <= 0) return;
        double speed = _frames.GetAnimationSpeed(Animation);
        if (speed <= 0 || _cycleDuration <= 0) return;
        _elapsed += delta * speed;
        bool loop = _frames.GetAnimationLoop(Animation);
        if (loop) _elapsed %= _cycleDuration;
        while (_elapsed >= _frames.GetFrameDuration(Animation, FrameIndex))
        {
            _elapsed -= _frames.GetFrameDuration(Animation, FrameIndex);
            if (loop && Backwards) FrameIndex = (FrameIndex + _frames.GetFrameCount(Animation) - 1) % _frames.GetFrameCount(Animation);
            else if (Backwards && FrameIndex > 0) FrameIndex--;
            else if (Backwards) { Playing = false; _elapsed = 0; break; }
            else if (FrameIndex + 1 < _frames.GetFrameCount(Animation)) FrameIndex++;
            else if (loop) FrameIndex = 0;
            else { Playing = false; _elapsed = 0; break; }
        }
    }
}

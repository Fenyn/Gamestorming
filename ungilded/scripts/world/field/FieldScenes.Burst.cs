using Godot;
using Ungilded.Fx;
using static Ungilded.World.FloorPlane;

namespace Ungilded.World;

/// <summary>A small effect at someone in a talk (<see cref="Story.Cutscene.SparkCue"/>).</summary>
public partial class FieldScenes
{
    /// <summary>Metres from the middle of the body to its side, where the effect shows.</summary>
    private const float BurstReach = 0.22f;

    /// <summary>Metres toward the camera from the pixel it shows on, so no picture hides it.</summary>
    private const float BurstInFront = 0.3f;

    public bool Burst(StringName id, StringName toward, PackedScene effect, float height, Color tint, float size, Vector2I? pixel = null)
    {
        if (_actors.ActorNode(id) is not { } body || effect.Instantiate() is not OneShotFx burst) return false;
        var way = _actors.ActorNode(toward) is { } other ? Flat(other.GlobalPosition - body.GlobalPosition).Normalized() : Vector2.Zero;
        (burst.Tint, burst.FxScale) = (tint, size);
        AddChild(burst);
        burst.GlobalPosition = body.GlobalPosition + new Vector3(way.X * BurstReach, height, way.Y * BurstReach) + Camera.Camera.GlobalBasis.Z * BurstInFront;
        if (pixel is { } at && FieldActors.ActorOf(body)?.Sprite is { } sprite)
            burst.GlobalPosition = sprite.OnBody(body.GlobalPosition + sprite.PointOf(at)) + Camera.Camera.GlobalBasis.Z * BurstInFront;
        return true;
    }

    public Vector2? OnScreen(StringName id, Vector2I pixel)
        => _actors.ActorNode(id) is { } body && FieldActors.ActorOf(body)?.Sprite is { } sprite ? Camera.Camera.UnprojectPosition(body.GlobalPosition + sprite.PointOf(pixel)) : null;

    private Tween? _quake;

    public bool FillSigil(float share, float seconds)
    {
        if (_actors.Sigil is not { } sigil) return false;
        sigil.Fill(share, seconds);
        return true;
    }

    public bool Quake(float amplitude, float seconds)
    {
        var shake = Camera.Shake;
        float trauma = amplitude / shake.MaxOffset;
        _quake?.Kill();
        _quake = CreateTween();
        _quake.TweenMethod(Callable.From<float>(_ => shake.AddTrauma(Mathf.Max(0f, trauma - shake.Trauma))), 0f, 1f, seconds);
        return true;
    }
}

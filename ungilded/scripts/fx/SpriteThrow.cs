using Godot;
using Ungilded.Terrain;

namespace Ungilded.Fx;

/// <summary>
/// One-shot thrown sprite, such as a spider's net: a row of frames flies from the thrower to the target
/// on a flat arc, each frame shown once, then the last frame stays on the target and fades.
/// The caller sets <see cref="Start"/>, <see cref="End"/> and <see cref="BodyPixelSize"/> before AddChild.
/// Positions are in the parent's space.
/// </summary>
public partial class SpriteThrow : OneShotFx
{
    [Export] public Vector3 Start { get; set; }
    [Export] public Vector3 End { get; set; }
    /// <summary>The thrower's sprite pixel size in metres, so both share one pixel grid.</summary>
    [Export] public float BodyPixelSize { get; set; } = 0.02f;
    [Export] public float MetresPerSecond { get; set; } = 9f;
    [Export] public float MinFlightSeconds { get; set; } = 0.18f;
    [Export] public float ApexPerMetre { get; set; } = 0.08f;
    /// <summary>Metres behind its line, away from the camera, at the start of the flight and none at the end, so a unit
    /// that stands before the thrower covers the sprite.</summary>
    [Export] public float StartBehind { get; set; }
    /// <summary>How long the last frame stays on a target that was hit.</summary>
    [Export] public float StaySeconds { get; set; } = 0.5f;
    [Export] public float FadeSeconds { get; set; } = 0.15f;

    /// <summary>False for a miss: the sprite is gone as it lands.</summary>
    public bool Hits { get; set; } = true;
    public float FlightSeconds => Mathf.Max(MinFlightSeconds, Start.DistanceTo(End) / MetresPerSecond);

    protected override void Build(Tween tween)
    {
        var sprite = GetNode<Sprite3D>("%Sprite");
        PixelSprite.Configure(sprite);
        sprite.Shaded = true;
        sprite.PixelSize = BodyPixelSize;
        var toLocal = Transform.AffineInverse();
        Vector3 from = toLocal * Start, to = toLocal * End;
        float flight = FlightSeconds, apex = Start.DistanceTo(End) * ApexPerMetre;
        sprite.FlipH = GetViewport().GetCamera3D() is { } camera && (GlobalBasis * (to - from)).Dot(camera.GlobalBasis.X) < 0f;
        var behind = GetViewport().GetCamera3D() is { } eye ? GlobalBasis.Inverse() * (-eye.GlobalBasis.Z * StartBehind) : Vector3.Zero;
        void Fly(float s)
        {
            sprite.Position = from.Lerp(to, s) + Vector3.Up * (4f * apex * s * (1f - s)) + behind * (1f - s);
            sprite.Frame = Mathf.Min((int)(s * sprite.Hframes), sprite.Hframes - 1);
        }
        Fly(0f);
        tween.TweenMethod(Callable.From<float>(Fly), 0f, 1f, flight);
        if (!Hits) return;
        tween.TweenCallback(Callable.From(() => sprite.AlphaCut = SpriteBase3D.AlphaCutMode.Disabled)).SetDelay(flight + StaySeconds);
        tween.TweenProperty(sprite, "modulate:a", 0f, FadeSeconds).SetDelay(flight + StaySeconds);
    }
}

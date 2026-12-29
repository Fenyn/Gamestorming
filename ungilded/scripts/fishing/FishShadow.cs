using Godot;

namespace Ungilded.Fishing;

/// <summary>The shadow of one fish on the water.</summary>
public partial class FishShadow : MeshInstance3D
{
    [Export] public float FadeSeconds { get; set; } = 0.7f;

    /// <summary>Swings of the tail a second: at ease, on the way to a lure, and in flight or on the hook.</summary>
    [Export] public float EaseBeat { get; set; } = 0.9f;
    [Export] public float HuntBeat { get; set; } = 2.2f;
    [Export] public float FleeBeat { get; set; } = 4f;

    /// <summary>How far the tail swings, as a share of the length.</summary>
    [Export] public float Wag { get; set; } = 0.09f;
    [Export] public float FleeWag { get; set; } = 0.13f;

    /// <summary>The plane's length and width for a fish one metre long.</summary>
    [Export] public Vector2 Room { get; set; } = new(1.1f, 0.8f);

    private static readonly StringName LengthName = "body_length", GirthName = "girth", WagName = "wag", BeatName = "beat", ShadeName = "shade";
    private float _beat, _wag, _fade;

    public ShoalFish? Fish { get; private set; }

    public void Take(ShoalFish fish)
    {
        Fish = fish;
        Scale = new(fish.Body * Room.X, 1f, fish.Body * Room.Y);
        SetInstanceShaderParameter(LengthName, fish.Body);
        SetInstanceShaderParameter(GirthName, fish.Kind.Girth);
    }

    /// <param name="height">The world height it is drawn at.</param>
    /// <param name="leaves">It fades away.</param>
    /// <returns>False once it can't be seen any more.</returns>
    public bool Show(float delta, float height, bool leaves)
    {
        if (Fish is not { } fish) return false;
        bool flees = fish.Mood == FishMood.Flees;
        _fade = Mathf.MoveToward(_fade, leaves || flees ? 0f : 1f, delta / FadeSeconds);
        float beat = fish.Mood switch { FishMood.Flees or FishMood.Hooked => FleeBeat, FishMood.Comes => HuntBeat, _ => EaseBeat };
        _beat = Mathf.PosMod(_beat + beat * delta * Mathf.Tau, Mathf.Tau);
        _wag = Mathf.MoveToward(_wag, flees ? FleeWag : Wag, delta);
        var way = Vector2.FromAngle(fish.Heading);
        var middle = fish.At - way * fish.Body * 0.5f;
        GlobalPosition = new(middle.X, height, middle.Y);
        GlobalRotation = new(0f, -fish.Heading, 0f);
        SetInstanceShaderParameter(BeatName, _beat);
        SetInstanceShaderParameter(WagName, _wag);
        SetInstanceShaderParameter(ShadeName, _fade * fish.Kind.Shade);
        return _fade > 0f || !leaves && !flees;
    }
}

using System;
using Godot;
using Godot.Collections;
using Ungilded.Combat;

namespace Ungilded.World;

/// <summary>A thing of a map one of the party works on, which moves with the pictures of their clips. After a clip it stays as the last picture
/// left it. It looks last in each frame, so a picture and its thing change together.</summary>
public abstract partial class ClipThing : Node3D
{
    public static readonly StringName Group = "ward_clip_things";

    /// <summary>The hero id of the one who works on it.</summary>
    [Export] public StringName HeroId { get; set; } = "player";

    /// <summary>For each clip, one value a picture.</summary>
    [Export] public Dictionary<StringName, float[]> Clips { get; set; } = new();

    /// <summary>The picture of <see cref="HeroId"/>. The map sets it.</summary>
    public Func<BillboardSpriteAnimator?>? Worker { get; set; }

    private const int AfterEveryone = 1000;

    private float _value;

    public override void _Ready()
    {
        AddToGroup(Group);
        ProcessPriority = AfterEveryone;
        Rest();
    }

    public override void _Process(double delta)
    {
        if (Worker?.Invoke() is not { DrawnClip: { } clip } sprite || !Clips.TryGetValue(clip, out var values) || values.Length == 0) return;
        float value = values[Mathf.Min(sprite.DrawnFrame, values.Length - 1)];
        if (value == _value) return;
        float before = _value;
        _value = value;
        Apply(before, value);
    }

    /// <summary>Back to 0, with no sound.</summary>
    public void Rest() => Apply(_value = 0f, 0f);

    protected abstract void Apply(float before, float value);
}

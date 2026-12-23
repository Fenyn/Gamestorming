using Godot;
using Ungilded.Combat;

namespace Ungilded.Story.Cutscene;

/// <summary>The set's air: dust motes in the lantern's light and the colour grade a
/// <see cref="GradeCue"/> blends.</summary>
public partial class CutsceneSet
{
    /// <summary>Dust drifting in the light of the lantern an actor carries.</summary>
    [Export] public PackedScene? MoteScene { get; set; }

    /// <summary>The lantern lights the set with shadows, and motes drift in its light.</summary>
    private void LightFrom(HandLantern lantern)
    {
        lantern.LightsRoom = true;
        lantern.SpareHeroes();
        if (MoteScene != null) lantern.RoomLight.AddChild(MoteScene.Instantiate());
    }

    /// <summary>The tint the grade is at or blending to. White is neutral.</summary>
    public Color GradeTint { get; private set; } = Colors.White;

    private Node2D _grade = null!;
    private Tween? _gradeTween;

    /// <summary>Blend the grade from where it is to <paramref name="tint"/> over
    /// <paramref name="seconds"/>. The overlay hides once it is back at white.</summary>
    public void BlendGrade(Color tint, float seconds)
    {
        _gradeTween?.Kill();
        GradeTint = tint;
        _grade.Visible = true;
        var tween = CreateTween();
        _gradeTween = tween;
        tween.TweenProperty(_grade, "modulate", tint, Mathf.Max(seconds, 0f));
        if (tint == Colors.White) tween.TweenCallback(Callable.From(() => _grade.Visible = false));
    }
}

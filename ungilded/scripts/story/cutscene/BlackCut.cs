using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Black over the whole view from its first frame, with an authored effect and its sound in the
/// "strike" animation, a silence, and a slow return of the view.</summary>
public partial class BlackCut : CanvasLayer
{
    [Export] public AnimationPlayer Anim { get; set; } = null!;

    /// <summary>The black and everything on it.</summary>
    [Export] public CanvasItem Cover { get; set; } = null!;

    [Export] public StringName StrikeAnimation { get; set; } = "strike";

    /// <summary>Seconds of black from the first frame to the start of the return.</summary>
    [Export] public float BlackSeconds { get; set; } = 2.4f;

    /// <summary>The music and the sounds of the place stop with the blow.</summary>
    [Export] public bool Hushes { get; set; } = true;

    /// <summary>What a cut on the walkable field moves to where the blow lands. Null: the effect has its own place.</summary>
    [Export] public Node2D? Mark { get; set; }

    /// <summary>Seconds the view takes to come back.</summary>
    [Export] public float LiftSeconds { get; set; } = 1.4f;

    /// <summary>Play the effect and wait out the black.</summary>
    public async Task Strike()
    {
        if (Hushes) Audio.SoundBoard.Instance?.Hush();
        Anim.Play(StrikeAnimation);
        await ToSignal(GetTree().CreateTimer(BlackSeconds), SceneTreeTimer.SignalName.Timeout);
    }

    public async Task Lift()
    {
        var tween = CreateTween().SetTrans(Tween.TransitionType.Sine);
        tween.TweenProperty(Cover, "modulate:a", 0f, LiftSeconds);
        await ToSignal(tween, Tween.SignalName.Finished);
    }
}

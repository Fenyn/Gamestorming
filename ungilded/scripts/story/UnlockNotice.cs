using System.Threading.Tasks;
using Godot;
using Ungilded.Autoload;

namespace Ungilded.Story;

/// <summary>A line and a Continue button in the middle of the black. Above the fade.</summary>
public partial class UnlockNotice : CanvasLayer
{
    [Export] public Control Box { get; set; } = null!;
    [Export] public Button Continue { get; set; } = null!;
    [Export] public float FadeSeconds { get; set; } = 0.4f;

    /// <summary>Seconds before Continue takes a press, so the press that ended the scene can't close the box.</summary>
    [Export] public float HoldSeconds { get; set; } = 0.8f;

    /// <summary>Show the box. Completes once the player continues.</summary>
    public async Task Play()
    {
        ModalStack.Instance?.Push(this);
        Continue.Disabled = true;
        Box.Modulate = Box.Modulate with { A = 0f };
        var fade = Blend(1f);
        await ToSignal(GetTree().CreateTimer(HoldSeconds), SceneTreeTimer.SignalName.Timeout);
        await fade;
        Continue.Disabled = false;
        Continue.GrabFocus();
        await ToSignal(Continue, BaseButton.SignalName.Pressed);
        Continue.Disabled = true;
        await Blend(0f);
        ModalStack.Instance?.Pop(this);
    }

    private async Task Blend(float alpha)
    {
        var tween = CreateTween();
        tween.TweenProperty(Box, "modulate:a", alpha, FadeSeconds);
        await ToSignal(tween, Tween.SignalName.Finished);
    }
}

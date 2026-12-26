using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story;

/// <summary>A picture on black that fades in, stays and fades out. An advance key or click ends the stay.</summary>
public partial class TitleCard : CanvasLayer
{
    [Export] public CanvasItem Art { get; set; } = null!;

    /// <summary>Seconds of black before the picture.</summary>
    [Export] public float BlackSeconds { get; set; } = 1.2f;

    [Export] public float FadeInSeconds { get; set; } = 2f;
    [Export] public float HoldSeconds { get; set; } = 4f;
    [Export] public float FadeOutSeconds { get; set; } = 1.5f;

    private TaskCompletionSource? _held;

    public override void _Ready() => Art.Modulate = Art.Modulate with { A = 0f };

    public async Task Play()
    {
        await Blend(1f, FadeInSeconds, BlackSeconds);
        var held = _held = new TaskCompletionSource();
        GetTree().CreateTimer(HoldSeconds).Timeout += () => held.TrySetResult();
        await held.Task;
        await Blend(0f, FadeOutSeconds, 0f);
    }

    public override void _Input(InputEvent @event)
    {
        if (_held == null || !(StoryInput.IsAdvanceKey(@event) || StoryInput.IsAdvanceClick(@event))) return;
        _held.TrySetResult();
        GetViewport().SetInputAsHandled();
    }

    private async Task Blend(float alpha, float seconds, float wait)
    {
        var tween = CreateTween();
        if (wait > 0f) tween.TweenInterval(wait);
        tween.TweenProperty(Art, "modulate:a", alpha, seconds);
        await ToSignal(tween, Tween.SignalName.Finished);
    }
}

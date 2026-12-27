using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story;

/// <summary>A picture that fades in, stays and fades out, on black or over a painting. An advance key or click ends the stay.</summary>
public partial class TitleCard : CanvasLayer
{
    [Export] public Control Art { get; set; } = null!;

    /// <summary>Seconds before the picture.</summary>
    [Export] public float BlackSeconds { get; set; } = 1.2f;

    [Export] public float FadeInSeconds { get; set; } = 2f;
    [Export] public float HoldSeconds { get; set; } = 4f;
    /// <summary>None leaves the picture up when <see cref="Play"/> ends.</summary>
    [Export] public float FadeOutSeconds { get; set; } = 1.5f;

    /// <summary>Art pixels the picture comes down as it fades in.</summary>
    [Export] public int SettleSteps { get; set; }

    /// <summary>Screen pixels to one art pixel.</summary>
    [Export] public int PixelSize { get; set; } = 3;

    private TaskCompletionSource? _held;

    public override void _Ready() => Art.Modulate = Art.Modulate with { A = 0f };

    public async Task Play()
    {
        if (SettleSteps > 0) Settle();
        await Blend(1f, FadeInSeconds, BlackSeconds);
        var held = _held = new TaskCompletionSource();
        GetTree().CreateTimer(HoldSeconds).Timeout += () => held.TrySetResult();
        await held.Task;
        if (FadeOutSeconds > 0f) await Blend(0f, FadeOutSeconds, 0f);
    }

    public override void _Input(InputEvent @event)
    {
        if (_held == null || !(StoryInput.IsAdvanceKey(@event) || StoryInput.IsAdvanceClick(@event))) return;
        _held.TrySetResult();
        GetViewport().SetInputAsHandled();
    }

    private void Settle()
    {
        float rest = Art.Position.Y;
        void Raise(float steps) => Art.Position = Art.Position with { Y = rest - Mathf.Round(steps) * PixelSize };
        Raise(SettleSteps);
        var tween = CreateTween();
        tween.TweenInterval(BlackSeconds);
        tween.TweenMethod(Callable.From<float>(Raise), (float)SettleSteps, 0f, FadeInSeconds).SetTrans(Tween.TransitionType.Quad).SetEase(Tween.EaseType.Out);
    }

    private async Task Blend(float alpha, float seconds, float wait)
    {
        var tween = CreateTween();
        if (wait > 0f) tween.TweenInterval(wait);
        tween.TweenProperty(Art, "modulate:a", alpha, seconds);
        await ToSignal(tween, Tween.SignalName.Finished);
    }
}

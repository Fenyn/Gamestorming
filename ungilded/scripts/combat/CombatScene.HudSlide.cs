using System.Threading.Tasks;
using Godot;

namespace Ungilded.Combat;

/// <summary>The HUD's entrance after a hosted intro: it rises <see cref="HudSlidePixels"/> into place
/// and fades in over <see cref="HudSlideSeconds"/>.</summary>
public partial class CombatScene
{
    [Export] public double HudSlideSeconds { get; set; } = 0.25;
    [Export] public float HudSlidePixels { get; set; } = 24f;

    private Tween? _hudSlide;
    private TaskCompletionSource? _hudSlid;

    /// <summary>True while the HUD slides in.</summary>
    public bool HudSliding => _hudSlid != null;

    /// <summary>Show the HUD with its slide. Ends when it is in place, or at once when the encounter stops.</summary>
    public Task SlideHudIn()
    {
        EndHudSlide();
        _hud.Visible = true;
        _hud.Offset = new Vector2(0f, HudSlidePixels);
        _tacticalHud.Modulate = Colors.Transparent;
        var done = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        _hudSlid = done;
        _hudSlide = CreateTween().SetParallel().SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.Out);
        _hudSlide.TweenProperty(_hud, "offset", Vector2.Zero, HudSlideSeconds);
        _hudSlide.TweenProperty(_tacticalHud, "modulate", Colors.White, HudSlideSeconds);
        _hudSlide.Chain().TweenCallback(Callable.From(EndHudSlide));
        return done.Task;
    }

    /// <summary>Put the HUD in place now and release the slide's waiter.</summary>
    private void EndHudSlide()
    {
        _hudSlide?.Kill();
        _hudSlide = null;
        _hud.Offset = Vector2.Zero;
        _tacticalHud.Modulate = Colors.White;
        var done = _hudSlid;
        _hudSlid = null;
        done?.TrySetResult();
    }
}

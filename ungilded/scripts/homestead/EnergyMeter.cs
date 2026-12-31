using Godot;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>The upright bar of the leader's energy. The numbers are on its hover.</summary>
public partial class EnergyMeter : Control
{
    [Export] public StyleBox PlentyFill { get; set; } = null!;
    [Export] public StyleBox LowFill { get; set; } = null!;
    [Export] public Color MarkTint { get; set; } = Colors.White;
    [Export] public Color EmptyTint { get; set; } = Colors.Red;
    [Export] public float EaseSeconds { get; set; } = 0.25f;

    /// <summary>How far the meter shakes to each side, how often, and how long one shake takes.</summary>
    [Export] public float ShakePixels { get; set; } = 4f;
    [Export] public int Shakes { get; set; } = 3;
    [Export] public float ShakeSeconds { get; set; } = 0.08f;

    private Control _body = null!;
    private Godot.Range _bar = null!;
    private PixelMark _mark = null!;
    private Tween? _ease, _shake;
    private int? _shown;

    public override void _Ready() => (_body, _bar, _mark) = (GetNode<Control>("%Body"), GetNode<Godot.Range>("%Bar"), GetNode<PixelMark>("%Mark"));

    public void Show(HomesteadState state)
    {
        if (_shown == state.Energy) return;
        bool first = _shown == null;
        _shown = state.Energy;
        TooltipText = state.EnergyText;
        _bar.MaxValue = state.Data.Energy.Max;
        _bar.AddThemeStyleboxOverride("fill", state.EnergyIsLow ? LowFill : PlentyFill);
        _mark.Tint = state.Energy == 0 ? EmptyTint : MarkTint;
        _ease?.Kill();
        if (first || !IsInsideTree())
        {
            _bar.Value = state.Energy;
            return;
        }
        _ease = CreateTween();
        _ease.TweenProperty(_bar, "value", state.Energy, EaseSeconds).SetTrans(Tween.TransitionType.Quad).SetEase(Tween.EaseType.Out);
    }

    /// <summary>The leader is too tired for what was asked.</summary>
    public void Shake()
    {
        _shake?.Kill();
        _body.Position = Vector2.Zero;
        _shake = CreateTween();
        _shake.TweenMethod(Callable.From<float>(t => _body.Position = Vector2.Right * Mathf.Round(Mathf.Sin(t * Mathf.Tau) * ShakePixels)), 0f, (float)Shakes, Shakes * ShakeSeconds);
    }
}

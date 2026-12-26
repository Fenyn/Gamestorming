using Godot;

namespace Ungilded.UI;

/// <summary>The coloured line under a page's title. It draws itself across from the left.</summary>
public partial class AccentRule : Control
{
    [Export] public Color Accent { get; set; }

    private Tween? _drawing;
    private float _drawn = 1f;

    public void Wipe()
    {
        Clear();
        Reach(1f);
    }

    public void Clear()
    {
        _drawing?.Kill();
        SetDrawn(0f);
    }

    /// <summary>Draw on, or back, to <paramref name="share"/> of the line.</summary>
    public void Reach(float share)
    {
        _drawing?.Kill();
        _drawing = CreateTween().SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.Out);
        _drawing.TweenMethod(Callable.From<float>(SetDrawn), _drawn, share, MenuMotion.Seconds(this, "wipe"));
    }

    private void SetDrawn(float share)
    {
        _drawn = share;
        QueueRedraw();
    }

    public override void _Draw() => DrawRect(new Rect2(0, 0, Size.X * _drawn, Size.Y), Accent);
}

using Godot;

namespace Ungilded.UI;

/// <summary>A flat bar of what is carried or stored, with a notch where the load begins to tell.</summary>
public partial class LoadBar : Control
{
    [Export] public Color Ground { get; set; } = Colors.Black;
    [Export] public Color Fill { get; set; } = Colors.White;
    [Export] public Color Over { get; set; } = Colors.Red;
    [Export] public Color Notch { get; set; } = Colors.White;
    [Export] public float NotchWidth { get; set; } = 3f;
    /// <summary>How far the notch stands out over and under the bar.</summary>
    [Export] public float NotchReach { get; set; } = 4f;

    private float _share;
    private float? _notch;
    private bool _over;

    /// <param name="notch">Where the notch stands, 0 to 1, or null for none.</param>
    public void Present(float share, bool over, float? notch = null)
    {
        (_share, _over, _notch) = (Mathf.Clamp(share, 0f, 1f), over, notch);
        QueueRedraw();
    }

    public override void _Draw()
    {
        DrawRect(new Rect2(Vector2.Zero, Size), Ground);
        DrawRect(new Rect2(0f, 0f, Mathf.Round(Size.X * _share), Size.Y), _over ? Over : Fill);
        if (_notch is { } at) DrawRect(new Rect2(Mathf.Round(Size.X * at) - NotchWidth / 2f, -NotchReach, NotchWidth, Size.Y + NotchReach * 2f), Notch);
    }
}

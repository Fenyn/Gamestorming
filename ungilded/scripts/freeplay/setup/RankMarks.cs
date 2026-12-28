using Godot;

namespace Ungilded.Freeplay.Setup;

/// <summary>Three squares: trained, expert, master.</summary>
public partial class RankMarks : Control
{
    private const int Count = 3;
    [Export] public float Side { get; set; } = 10;
    [Export] public float Gap { get; set; } = 3;
    [Export] public float Line { get; set; } = 2;

    private int _filled;
    private Color _tint = Colors.White;
    public Color Tint { get => _tint; set { _tint = value; QueueRedraw(); } }

    public void Show(int? filled)
    {
        Visible = filled != null;
        _filled = filled ?? 0;
        CustomMinimumSize = new(Count * Side + (Count - 1) * Gap, Side);
        QueueRedraw();
    }

    public override void _Draw()
    {
        float top = Mathf.Floor((Size.Y - Side) / 2);
        for (int n = 0; n < Count; n++)
        {
            var box = new Rect2(n * (Side + Gap), top, Side, Side);
            if (n < _filled) DrawRect(box, Tint); else DrawRect(box.Grow(-Line / 2), Tint, false, Line);
        }
    }
}

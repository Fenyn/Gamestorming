using Godot;

namespace Ungilded.UI;

/// <summary>A row of small squares: filled for a slot that is left, an outline for a spent one.</summary>
public partial class SlotPips : Control
{
    [Export] public float Side { get; set; }
    [Export] public float Gap { get; set; }
    [Export] public float Line { get; set; }
    [Export] public Color Left { get; set; }
    [Export] public Color Spent { get; set; }

    private int _left, _most;

    public void Show(int left, int most)
    {
        (_left, _most) = (left, most);
        CustomMinimumSize = new Vector2(most * (Side + Gap) - (most > 0 ? Gap : 0), Side);
        QueueRedraw();
    }

    public override void _Draw()
    {
        float start = (Size.X - CustomMinimumSize.X) / 2;
        for (int i = 0; i < _most; i++)
        {
            var square = new Rect2(start + i * (Side + Gap), (Size.Y - Side) / 2, Side, Side);
            if (i < _left) DrawRect(square, Left);
            else DrawRect(square.Grow(-Line / 2), Spent, filled: false, width: Line);
        }
    }
}

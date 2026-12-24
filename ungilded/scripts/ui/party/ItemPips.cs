using Godot;

namespace Ungilded.UI;

/// <summary>A row of the same small picture, one for each item.</summary>
public partial class ItemPips : Control
{
    /// <summary>Width and height of one picture.</summary>
    [Export] public float PipSize { get; set; }
    /// <summary>From one picture's left edge to the next. Less than the size where pictures have empty sides.</summary>
    [Export] public float Step { get; set; }

    private Texture2D? _picture;
    private int _count;

    public float WidthOf(int count) => count < 1 ? 0 : (count - 1) * Step + PipSize;

    public void Show(Texture2D picture, int count)
    {
        (_picture, _count) = (picture, count);
        CustomMinimumSize = new Vector2(WidthOf(count), PipSize);
        QueueRedraw();
    }

    public override void _Draw()
    {
        for (int i = 0; _picture != null && i < _count; i++)
            DrawTextureRect(_picture, new Rect2(i * Step, 0, PipSize, PipSize), false);
    }
}

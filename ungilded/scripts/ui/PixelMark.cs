using Godot;

namespace Ungilded.UI;

/// <summary>A small mark in one color, drawn from rows of letters: # is a block, anything else is empty.</summary>
public partial class PixelMark : Control
{
    [Export] public string[] Rows { get; set; } = System.Array.Empty<string>();
    [Export] public int BlockPixels { get; set; } = 3;

    private Color _tint = Colors.White;

    [Export]
    public Color Tint
    {
        get => _tint;
        set
        {
            _tint = value;
            QueueRedraw();
        }
    }

    public override void _Draw()
    {
        for (int y = 0; y < Rows.Length; y++)
            for (int x = 0; x < Rows[y].Length; x++)
                if (Rows[y][x] == '#') DrawRect(new Rect2(x * BlockPixels, y * BlockPixels, BlockPixels, BlockPixels), _tint);
    }
}

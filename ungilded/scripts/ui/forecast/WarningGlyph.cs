using Godot;
using Ungilded.Combat;

namespace Ungilded.UI;

/// <summary>A small pixel glyph for a rest-state warning, drawn from a 9x9 bitmap: an eye for a flat check,
/// chevrons for MAP, a shield for cover.</summary>
public partial class WarningGlyph : Control
{
    /// <summary>Screen pixels per bitmap pixel.</summary>
    [Export] public int PixelSize { get; set; } = 2;

    private static readonly string[] Eye =
    {
        ".........",
        ".........",
        "...###...",
        ".##...##.",
        "#...#...#",
        ".##...##.",
        "...###...",
        ".........",
        ".........",
    };

    private static readonly string[] Chevrons =
    {
        ".........",
        "#...#....",
        ".#...#...",
        "..#...#..",
        "...#...#.",
        "..#...#..",
        ".#...#...",
        "#...#....",
        ".........",
    };

    private static readonly string[] Shield =
    {
        "#########",
        "#.......#",
        "#...#...#",
        "#...#...#",
        "#.#####.#",
        ".#..#..#.",
        "..#.#.#..",
        "...#.#...",
        "....#....",
    };

    private WarningKind _kind;

    public WarningKind Kind
    {
        get => _kind;
        set { _kind = value; QueueRedraw(); }
    }

    public override void _Draw()
    {
        var rows = _kind switch { WarningKind.FlatCheck => Eye, WarningKind.Map => Chevrons, _ => Shield };
        var origin = ((Size - new Vector2(rows[0].Length, rows.Length) * PixelSize) / 2).Floor();
        for (int y = 0; y < rows.Length; y++)
            for (int x = 0; x < rows[y].Length; x++)
                if (rows[y][x] == '#') DrawRect(new Rect2(origin + new Vector2(x, y) * PixelSize, Vector2.One * PixelSize), UiColors.HpMid);
    }
}

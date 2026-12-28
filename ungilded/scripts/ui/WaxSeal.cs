using Godot;

namespace Ungilded.UI;

/// <summary>The dark red wax seal of a creature whose every fact is known: an open book pressed into it.</summary>
public partial class WaxSeal : Control
{
    [Export] public Color Edge { get; set; } = new(0.251f, 0.078f, 0.078f);
    [Export] public Color Shade { get; set; } = new(0.384f, 0.11f, 0.102f);
    [Export] public Color Wax { get; set; } = new(0.525f, 0.157f, 0.133f);
    [Export] public Color Shine { get; set; } = new(0.698f, 0.275f, 0.22f);

    private static readonly string[] Rows =
    {
        ".........ddd.........",
        ".......dddlldd.......",
        ".....ddllllllmo......",
        "....ddllooooommo.....",
        "...dlloommmmmodmo....",
        "..dllommmmmmmmmdoo...",
        "..dlomooommmooomdoo..",
        "..dloolllooolllodmoo.",
        "..domollllollllomddo.",
        "..domoloololoolomlddo",
        "..domollllollllomlddo",
        ".dlomoloololoolomlddo",
        ".dlomollllollllomldo.",
        ".dmmoooooooooooolddo.",
        ".ommdmmmmmommmmmldo..",
        "..ommdmmmmmmmmmldoo..",
        "..ommmddmmmmmllddo...",
        "...ommmmdlllldddo....",
        "....ooooooddddoo.....",
        "..........oooo.......",
        ".....................",
    };

    /// <summary>Drawn in whole pixels, as large as the control has room for.</summary>
    public override void _Draw()
    {
        float grain = Mathf.Max(1f, Mathf.Floor(Mathf.Min(Size.X, Size.Y) / Rows.Length));
        var corner = ((Size - Vector2.One * grain * Rows.Length) * 0.5f).Floor();
        for (int y = 0; y < Rows.Length; y++)
            for (int x = 0; x < Rows[y].Length; x++)
                if (Ink(Rows[y][x]) is { } ink) DrawRect(new Rect2(corner + new Vector2(x, y) * grain, Vector2.One * grain), ink);
    }

    private Color? Ink(char mark) => mark switch { 'o' => Edge, 'd' => Shade, 'm' => Wax, 'l' => Shine, _ => null };
}

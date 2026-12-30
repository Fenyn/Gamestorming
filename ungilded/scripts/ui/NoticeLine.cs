using Godot;

namespace Ungilded.UI;

/// <summary>A line of news. A death stands on a line of its own below it, with the skull.</summary>
public partial class NoticeLine : RichTextLabel
{
    [Export] public ConditionIconSet Icons { get; set; } = null!;
    [Export] public Font DeathFont { get; set; } = null!;
    [Export] public Color DeathInk { get; set; } = Colors.White;
    [Export] public int BadgeSide { get; set; } = 32;

    /// <param name="died">"Fenwick died", or empty.</param>
    public void Present(string text, string died = "")
    {
        Clear();
        AddText(text);
        if (died.Length == 0) return;
        if (text.Length > 0) Newline();
        int side = Mathf.RoundToInt(PixelBadge.Snap(this, BadgeSide));
        AddImage(Icons.Tile("Dead"), side, side, null, InlineAlignment.Center);
        PushFont(DeathFont);
        PushColor(DeathInk);
        AddText($" {died}");
        Pop();
        Pop();
    }
}

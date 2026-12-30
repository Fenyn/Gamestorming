using Godot;

namespace Ungilded.Homestead;

/// <summary>The day, the time and the gold.</summary>
public partial class ClockPanel : Control
{
    [Export] public Texture2D Sun { get; set; } = null!;
    [Export] public Texture2D Moon { get; set; } = null!;

    /// <summary>The moon stands from this minute of the day on.</summary>
    [Export] public int MoonFrom { get; set; } = 1200;

    public void Show(DayClock clock, int gold)
    {
        GetNode<TextureRect>("%Sky").Texture = clock.Minute < MoonFrom ? Sun : Moon;
        GetNode<Label>("%Day").Text = $"{DayClock.Weekdays[clock.Weekday]} · {clock.DayText(clock.Day)}";
        GetNode<Label>("%Time").Text = clock.SteppedText;
        GetNode<Label>("%Gold").Text = gold.ToString();
    }
}

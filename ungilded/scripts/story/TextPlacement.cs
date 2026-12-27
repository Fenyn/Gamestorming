using Godot;

namespace Ungilded.Story;

/// <summary>Where the <see cref="CinemaTextBox"/> stands on the screen.</summary>
public enum TextSpot
{
    /// <summary>The normal box along the bottom, for a line of a scene that sets another place.</summary>
    NormalBox,
    TopLeft,
    Top,
    TopRight,
    Left,
    Right,
    BottomLeft,
    Bottom,
    BottomRight,
    /// <summary>The box is at <see cref="TextPlacement.At"/>.</summary>
    Free,
}

/// <summary>Puts dialogue in the small <see cref="CinemaTextBox"/> at a place on the screen. Set it on a
/// <see cref="DialogueSequence"/> for all of its lines, or on one <see cref="DialogueLine"/>.</summary>
[GlobalClass]
public partial class TextPlacement : Resource
{
    [Export] public TextSpot Spot { get; set; } = TextSpot.Top;

    /// <summary>For <see cref="TextSpot.Free"/>: where the box's <see cref="Pivot"/> is, as a share of the screen, (0, 0) top left
    /// and (1, 1) bottom right. The box stays on the screen and off the black bars.</summary>
    [Export] public Vector2 At { get; set; } = new(0.5f, 0.5f);

    /// <summary>For <see cref="TextSpot.Free"/>: the point of the box that stands at <see cref="At"/>, as a share of its size. (1, 1) is the
    /// bottom right corner, so lines of any length end beside the one who speaks.</summary>
    [Export] public Vector2 Pivot { get; set; } = new(0.5f, 0.5f);

    /// <summary>The widest the box grows, as a share of the screen's width. Short lines make it smaller.</summary>
    [Export(PropertyHint.Range, "0.15,0.95,0.01")] public float MaxWidth { get; set; } = 0.4f;

    [Export] public bool ShowPortrait { get; set; }

    public bool IsCinema => Spot != TextSpot.NormalBox;

    /// <summary>Share of the free room left of and above the box.</summary>
    public Vector2 Share => Spot switch
    {
        TextSpot.TopLeft => new(0f, 0f),
        TextSpot.Top => new(0.5f, 0f),
        TextSpot.TopRight => new(1f, 0f),
        TextSpot.Left => new(0f, 0.5f),
        TextSpot.Right => new(1f, 0.5f),
        TextSpot.BottomLeft => new(0f, 1f),
        TextSpot.BottomRight => new(1f, 1f),
        _ => new(0.5f, 1f),
    };
}

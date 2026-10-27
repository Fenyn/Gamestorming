using Godot;

namespace Ungilded.UI;

/// <summary>The forecast's colours: signed modifiers in the ledgers, dim captions and values.</summary>
public partial class ForecastPalette : Resource
{
    /// <summary>A modifier that raises the actor's chance or damage.</summary>
    [Export] public Color Good { get; set; } = new(0.56f, 0.8f, 0.48f);

    /// <summary>A modifier that lowers it.</summary>
    [Export] public Color Bad { get; set; } = new(0.9f, 0.47f, 0.42f);

    [Export] public Color Dim { get; set; } = new(0.639f, 0.69f, 0.714f);
    [Export] public Color Text { get; set; } = new(0.91f, 0.925f, 0.914f);
    [Export] public Color Value { get; set; } = new(0.902f, 0.863f, 0.776f);

    public Color Sign(int value) => value > 0 ? Good : value < 0 ? Bad : Dim;
}

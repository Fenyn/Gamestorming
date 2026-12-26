using Godot;
using Ungilded.Story;

namespace Ungilded.Dev;

/// <summary>A start of the <see cref="DevJumpMenu"/> inside the lower ward: where the party stands and the steps behind it.</summary>
[GlobalClass]
public partial class WardJump : Resource
{
    [Export] public string Label { get; set; } = "";
    [Export] public string Screen { get; set; } = "";
    [Export] public string Exit { get; set; } = "A";

    /// <summary>The tile of <see cref="Screen"/>, counted from its north-west corner.</summary>
    [Export] public Vector2I Tile { get; set; }
    [Export] public Vector2 Facing { get; set; } = Vector2.Down;

    /// <summary>The story steps that are done.</summary>
    [Export] public string[] Done { get; set; } = System.Array.Empty<string>();

    public PlaceSave Place(string field) =>
        new() { Field = field, Screen = Screen, Exit = Exit, X = Tile.X, Y = Tile.Y, FacingX = Facing.X, FacingY = Facing.Y };
}

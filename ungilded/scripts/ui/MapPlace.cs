using System;
using Godot;

namespace Ungilded.UI;

/// <summary>One place on the <see cref="WardMap"/>. Places and sizes are in tiles of the map's screen.</summary>
public partial class MapPlace : Resource
{
    /// <summary>The label. Empty leaves the place without one.</summary>
    [Export] public string Name { get; set; } = "";

    [Export] public Rect2 Area { get; set; }

    /// <summary>From the middle of <see cref="Area"/> to the middle of the label.</summary>
    [Export] public Vector2 LabelOffset { get; set; }

    [Export] public StringName LabelStyle { get; set; } = "";

    /// <summary>Clear leaves the color of <see cref="LabelStyle"/>.</summary>
    [Export] public Color LabelColor { get; set; } = Colors.Transparent;

    /// <summary>The exit of the map's screen that leads in. Empty for a place the party can't enter.</summary>
    [Export] public string Door { get; set; } = "";

    /// <summary>The screens inside.</summary>
    [Export] public string[] Rooms { get; set; } = Array.Empty<string>();
}

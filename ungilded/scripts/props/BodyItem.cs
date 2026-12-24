using Godot;

namespace Ungilded.Props;

/// <summary>Something a dead body holds or lies beside, taken away by its id.</summary>
[GlobalClass]
[Tool]
public partial class BodyItem : Resource
{
    [Export] public StringName Id { get; set; } = "";

    /// <summary>A flat sprite lies on the floor at <see cref="Offset"/>. One that is not flat is drawn on
    /// the body's own canvas, in its hand or lap.</summary>
    [Export] public DecorSprite? Sprite { get; set; }

    /// <summary>Metres along the wall, to the right of a viewer facing it, and out from the wall.</summary>
    [Export] public Vector2 Offset { get; set; }

    /// <summary>Quarter turns, so the pixels stay on the floor's grid.</summary>
    [Export(PropertyHint.Range, "0,3,1")] public int Turns { get; set; }
}

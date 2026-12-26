using Godot;

namespace Ungilded.World;

/// <summary>An authored roamer on a field screen: a visible creature that wanders near its home
/// floor tile and starts a fight when the party touches it. Written by
/// <c>tools/world/paint_screen.gd</c> from a <c>roam:</c> header line.</summary>
public partial class RoamerMark : Marker3D
{
    /// <summary>The encounter table it rolls, as <see cref="Ungilded.Content.RoamerTables.Names"/> orders them.</summary>
    [Export(PropertyHint.Enum, "Rats,Deep,First,Sprigjacks,Vipers,Wolf,Grindylow,Boar,Bat,DireWolf")] public int Table { get; set; }

    /// <summary>Tiles it wanders from its home tile, along x and y.</summary>
    [Export(PropertyHint.Range, "1,12,1")] public int Range { get; set; } = 3;
}

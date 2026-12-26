using Godot;
using Ungilded.Look;

namespace Ungilded.World;

/// <summary>An authored interactable on a field screen (a skeleton, the sigil, a sluice, a grate)
/// at the centre of its floor tile, or of its wall tile for a sigil or sluice. Written by <c>tools/world/paint_screen.gd</c> from a
/// <c>prop:</c> header line.</summary>
public partial class PropMark : Marker3D
{
    /// <summary>As <see cref="PropKind"/>: 0 skeleton, 1 sigil, 2 sluice, 3 grate, 7 a named detail.</summary>
    [Export(PropertyHint.Enum, "Skeleton:0,Sigil:1,Sluice:2,Grate:3,Detail:7")] public int Kind { get; set; }

    /// <summary>The side of the wall tile that looks onto the floor: -1 none, 0 north, 1 east, 2 south, 3 west.</summary>
    [Export(PropertyHint.Range, "-1,3,1")] public int Side { get; set; } = ClimbSite.NoWall;

    /// <summary>The name of a detail: a scene in the dressing's <see cref="Ungilded.Props.SewerDressing.Details"/>. It stands
    /// on this floor tile, against the wall on <see cref="Side"/> of it when it names one.</summary>
    [Export] public string Detail { get; set; } = "";
}

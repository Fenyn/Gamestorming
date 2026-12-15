using Godot;
using Ungilded.Look;

namespace Ungilded.World;

/// <summary>An authored wall torch on a field screen, at the centre of its wall tile. Written by
/// <c>tools/world/paint_screen.gd</c> from a <c>torch:</c> header line.</summary>
public partial class TorchMark : Marker3D
{
    /// <summary>The face it hangs on, as <see cref="AuthoredTorch.Face"/>: 0 north, 1 east, 2 south, 3 west.</summary>
    [Export(PropertyHint.Enum, "North,East,South,West")] public int Face { get; set; }

    /// <summary>Metres above the floor the face looks onto.</summary>
    [Export] public float Height { get; set; }
}

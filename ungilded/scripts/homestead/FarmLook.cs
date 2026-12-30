using Godot;

namespace Ungilded.Homestead;

/// <summary>How the farm's squares look: one ground, one pattern and one edge for each kind of square.</summary>
[GlobalClass]
public partial class FarmLook : Resource
{
    [Export] public FarmBeds Beds { get; set; } = null!;
    [Export] public FarmTidy Tidy { get; set; } = null!;

    /// <summary>The road, the old fields' earth and the grid.</summary>
    [Export] public PackedScene Sheet { get; set; } = null!;

    /// <summary>The size of a crop at each growth step.</summary>
    [Export] public float[] StepSizes { get; set; } = [1f, 1f, 1f, 1f];
}

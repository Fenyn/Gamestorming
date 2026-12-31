using Godot;
using Ungilded.Props;

namespace Ungilded.World;

/// <summary>Root of a map's landmark scene (<see cref="FieldDressing.Landmarks"/>), for one that holds more than models:
/// people who wait or arrive for a story beat, and trees that fade as the scattered ones do.</summary>
public partial class FieldLandmark : Node3D
{
    [Export] public FieldFigure[] Figures { get; set; } = System.Array.Empty<FieldFigure>();
    /// <summary>Where the heroes stand for a beat that shows a picture.</summary>
    [Export] public StandMark[] Stands { get; set; } = System.Array.Empty<StandMark>();
    /// <summary>What the people of the map act out between the lines of a beat.</summary>
    [Export] public MapScene[] Scenes { get; set; } = System.Array.Empty<MapScene>();
    /// <summary>Beats that wait for an earlier one: beat id to the beat that must have played. Such a beat may have several
    /// spots, and the first one crossed plays it.</summary>
    [Export] public Godot.Collections.Dictionary<string, string> After { get; set; } = new();
    [Export] public TreeProp[] Trees { get; set; } = System.Array.Empty<TreeProp>();
}

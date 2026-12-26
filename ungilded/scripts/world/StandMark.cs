using Godot;

namespace Ungilded.World;

/// <summary>Where one hero stands while a beat of the field shows a picture, and the way it faces: the mark's own -Z.</summary>
public partial class StandMark : Marker3D
{
    [Export] public string Beat { get; set; } = "";

    [Export] public StringName HeroId { get; set; } = "";
}

using Godot;

namespace Ungilded.UI;

/// <summary>Where the heroes of a party stand on the menu.</summary>
[GlobalClass]
public partial class PartyStageLayout : Resource
{
    [Export] public float Spacing { get; set; }
    [Export] public float FrontScale { get; set; }
    [Export] public float BackScale { get; set; }
    [Export] public float FrontFeet { get; set; }
    [Export] public float BackFeet { get; set; }
    [Export] public float FrontPlateTop { get; set; }
    [Export] public float BackPlateTop { get; set; }
    /// <summary>How far a back hero's plate moves away from the front hero.</summary>
    [Export] public float BackPlateNudge { get; set; }
    [Export] public float PlateWidth { get; set; }
}

using Godot;

namespace Ungilded.Homestead;

/// <summary>The models of one crop, one for each growth step.</summary>
[GlobalClass]
public partial class CropLook : Resource
{
    [Export] public string Crop { get; set; } = "";
    [Export] public Mesh[] Steps { get; set; } = System.Array.Empty<Mesh>();

    /// <summary>Metres the wind moves it at one metre up.</summary>
    [Export] public float Sway { get; set; } = 0.06f;
}

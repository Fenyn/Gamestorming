using Godot;

namespace Ungilded.Homestead;

/// <summary>A place the large map names. It stands where the thing itself stands.</summary>
public partial class HomesteadLandmark : Marker3D
{
    [Export] public HomesteadMap Map { get; set; } = null!;
    [Export] public string Title { get; set; } = "";

    /// <summary>Its picture in map_marks.json. Empty for a place the ground itself shows, such as a dock.</summary>
    [Export] public string Mark { get; set; } = "";
}

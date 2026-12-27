using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>During a talk the camera swings to a view of its own round a place of the map, or back to the talk's. It is slow at both ends.</summary>
[GlobalClass]
public partial class SwingViewCue : StageCue
{
    /// <summary>The place it looks at (<see cref="World.TalkMark"/>). Empty: it goes back.</summary>
    [Export] public StringName Mark { get; set; } = "";

    /// <summary>Degrees round the place and up from the floor.</summary>
    [Export] public float Yaw { get; set; }
    [Export] public float Pitch { get; set; } = 24f;

    /// <summary>Metres to the camera.</summary>
    [Export] public float Metres { get; set; } = 7.5f;

    /// <summary>Seconds it takes. 0 cuts.</summary>
    [Export] public double Seconds { get; set; } = 1.4;

    public override bool SetsView => true;

    public override bool PlayOnField(IFieldCast cast) => cast.SwingView(Mark, Yaw, Pitch, Metres, Seconds);
}

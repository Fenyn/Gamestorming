using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>The camera goes closer to those who talk and stays there until the talk is over.</summary>
[GlobalClass]
public partial class CloseViewCue : StageCue
{
    /// <summary>Metres to the camera.</summary>
    [Export] public float Metres { get; set; } = 7f;

    /// <summary>Seconds it takes to get there.</summary>
    [Export] public double Seconds { get; set; } = 1.4;

    public override bool PlayOnField(IFieldCast cast) => true;
}

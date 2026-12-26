using Godot;
using Godot.Collections;

namespace Ungilded.Story.Cutscene;

/// <summary>Cues of a <see cref="PoseCue"/> that start on one frame of its clip.</summary>
[GlobalClass]
public partial class PoseMark : StageCue
{
    /// <summary>The frame, from 0. -1 is the end of a clip that does not loop.</summary>
    [Export] public int Frame { get; set; }

    [Export] public Array<StageCue> Cues { get; set; } = new();
}

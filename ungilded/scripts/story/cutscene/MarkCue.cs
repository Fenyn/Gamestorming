using System.Collections.Generic;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Walks one of the party to a named place on the map, then plays <see cref="Then"/>, whose delays count from the arrival.
/// A set walks its actors with <see cref="WalkCue"/>, so nothing plays there.</summary>
[GlobalClass]
public partial class MarkCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";
    [Export] public StringName Mark { get; set; } = "";

    /// <summary>The clip a figure of the map walks with, for one who carries something. Empty: the usual walk.</summary>
    [Export] public StringName Walk { get; set; } = "";

    /// <summary>Metres per second at which the feet of <see cref="Walk"/> keep their place. For one of the party, the pace of this walk; 0 is the usual one.</summary>
    [Export] public float WalkClipSpeed { get; set; }

    [Export] public StageCue[] Then { get; set; } = [];

    public override IEnumerable<StringName> People => [Actor];

    /// <summary>What is left of the walk.</summary>
    public override float SecondsOn(IFieldCast cast) => cast.WalkSeconds(Actor);

    public override bool PlayOnField(IFieldCast cast) => cast.WalkToMark(Actor, Mark, () =>
    {
        foreach (var cue in Then) cast.PlayAfter(cue.Delay, () => cue.PlayOnField(cast));
    }, Walk, WalkClipSpeed);
}

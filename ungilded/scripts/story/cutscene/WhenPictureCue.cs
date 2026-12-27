using System.Collections.Generic;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Waits for a picture of an actor's clip, such as a hammer blow, then plays <see cref="Then"/>.</summary>
[GlobalClass]
public partial class WhenPictureCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";
    [Export] public StringName Clip { get; set; } = "";

    /// <summary>The next of these to come up counts, from 0.</summary>
    [Export] public int[] Pictures { get; set; } = [];

    /// <summary>Longest wait in seconds.</summary>
    [Export] public float AtMost { get; set; } = 4f;

    /// <summary>Their delays count from the picture.</summary>
    [Export] public StageCue[] Then { get; set; } = [];

    public override IEnumerable<StringName> People => [Actor];

    public override bool PlayOnField(IFieldCast cast) => cast.WhenPicture(Actor, Clip, Pictures, AtMost, () =>
    {
        foreach (var cue in Then) cast.PlayAfter(cue.Delay, () => cue.PlayOnField(cast));
    });
}

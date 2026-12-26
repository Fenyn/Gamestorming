using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>An actor of the field plays clips one after another. Behind clips it still plays, they wait their turn; a looping clip
/// gives way at once. On a set only the first clip plays.</summary>
[GlobalClass]
public partial class RunCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";

    /// <summary>The clips' names without their side. Clips the art lacks are left out.</summary>
    [Export] public StringName[] Clips { get; set; } = [];

    /// <summary>Stand on the last picture until the actor walks or takes another pose.</summary>
    [Export] public bool Stays { get; set; }

    /// <summary>The pictures, counted from 0, on which the loop the actor holds may end, so that work under way is finished first.
    /// Empty: it gives way at once.</summary>
    [Export] public int[] LeavesLoopOn { get; set; } = [];

    /// <summary>Played once the last clip is over, with delays that count from there. Not after a clip that loops.</summary>
    [Export] public StageCue[] Then { get; set; } = [];

    /// <summary>Seconds the line waits, with <see cref="StageCue.Wait"/>.</summary>
    [Export] public float Seconds { get; set; }

    public override float FieldSeconds => Seconds;

    public override IEnumerable<StringName> People => [Actor];

    public override Task Play(CutsceneSet set)
    {
        if (Clips.Length > 0) set.Actor(Actor).Sprite.HoldPose(Clips[0], Stays);
        return Task.CompletedTask;
    }

    public override bool PlayOnField(IFieldCast cast) => cast.HoldRun(Actor, Clips, Stays, () =>
    {
        foreach (var cue in Then) cast.PlayAfter(cue.Delay, () => cue.PlayOnField(cast));
    }, LeavesLoopOn);
}

using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;

namespace Ungilded.Story.Cutscene;

/// <summary>An actor plays a clip of its own where it stands: it pours, drinks or nods. A clip that does
/// not loop goes back to the stand, or with <see cref="Stays"/> keeps its last frame; one that loops lasts until
/// the actor walks or takes another pose.</summary>
[GlobalClass]
public partial class PoseCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";

    /// <summary>The clip's name in the actor's art.</summary>
    [Export] public StringName Clip { get; set; } = "";

    [Export] public bool Stays { get; set; }

    /// <summary>The frame the clip starts at, counted from 0, so that people with the same clip do not move in step.</summary>
    [Export] public int From { get; set; }

    /// <summary>Stand on that frame instead of playing.</summary>
    [Export] public bool Still { get; set; }

    /// <summary><see cref="PoseMark"/>s: cues for single frames of the clip, such as the loose cup that goes as the hand takes it. A clip that is
    /// broken off leaves out the rest.</summary>
    [Export] public Array<StageCue> Marks { get; set; } = new();

    /// <summary>Played with the clip, such as a cue that hides the loose cup the clip has in its hand.</summary>
    [Export] public Array<StageCue> With { get; set; } = new();

    /// <summary>Played in its place while the art lacks the clip.</summary>
    [Export] public Array<StageCue> Otherwise { get; set; } = new();

    public override bool Passing => true;

    public override IEnumerable<StringName> People => [Actor];

    public override Task Play(CutsceneSet set)
    {
        bool posed = set.Actor(Actor).Pose(Clip, Stays, From, Still);
        set.PlayAlong(posed ? With : Otherwise);
        return posed && Marks.Count > 0 ? set.FollowMarks(set.Actor(Actor), Clip, Marks.OfType<PoseMark>().ToList()) : Task.CompletedTask;
    }
}

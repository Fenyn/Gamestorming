using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using Ungilded.Combat;

namespace Ungilded.Story.Cutscene;

/// <summary>Lays an actor on the ground, opens its eyes there, or stands it up.</summary>
[GlobalClass]
public partial class LieCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";

    [Export] public LyingPose Pose { get; set; } = LyingPose.Awake;

    /// <summary>Seconds the actor keeps the pose before the cue ends.</summary>
    [Export] public float Hold { get; set; }

    public override float FieldSeconds => Hold;

    public override IEnumerable<StringName> People => [Actor];

    public override Task Play(CutsceneSet set)
    {
        set.Actor(Actor).Sprite.SetLying(Pose);
        return Task.CompletedTask;
    }

    public override bool PlayOnField(IFieldCast cast) => cast.Lie(Actor, Pose);
}

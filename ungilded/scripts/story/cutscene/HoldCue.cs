using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Stands an actor in a pose that holds something, or back as usual.</summary>
[GlobalClass]
public partial class HoldCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";

    /// <summary>The sprite's clip name without its side: "book". Empty puts the thing away.
    /// A clip that does not loop puts itself away at its end, unless it <see cref="Stays"/>.</summary>
    [Export] public StringName Pose { get; set; } = "";

    /// <summary>A clip that does not loop stands on its last frame until the actor walks.</summary>
    [Export] public bool Stays { get; set; }

    /// <summary>Seconds the line waits on the field for the pose, with <see cref="StageCue.Wait"/>.</summary>
    [Export] public float Seconds { get; set; }

    public override float FieldSeconds => Seconds;

    public override IEnumerable<StringName> People => [Actor];

    public override Task Play(CutsceneSet set)
    {
        set.Actor(Actor).Sprite.HoldPose(Pose, Stays);
        return Task.CompletedTask;
    }

    public override bool PlayOnField(IFieldCast cast) => cast.Hold(Actor, Pose, Stays);
}

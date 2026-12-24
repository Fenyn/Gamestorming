using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Stands an actor in a pose that holds something, or back as usual.</summary>
[GlobalClass]
public partial class HoldCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";

    /// <summary>The sprite's clip name without its side: "book". Empty puts the thing away.</summary>
    [Export] public StringName Pose { get; set; } = "";

    public override Task Play(CutsceneSet set)
    {
        set.Actor(Actor).Sprite.HeldPose = Pose;
        return Task.CompletedTask;
    }

    public override bool PlayOnField(IFieldCast cast) => cast.Hold(Actor, Pose);
}

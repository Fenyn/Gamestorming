using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Walks an actor of the field up to the dead body in the room. A set walks its actors with
/// <see cref="WalkCue"/>, so nothing plays there.</summary>
[GlobalClass]
public partial class ApproachCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";

    /// <summary>Where the actor stops, metres from the body: along its wall to the right of a viewer
    /// facing it, and out from the wall.</summary>
    [Export] public Vector2 Offset { get; set; } = new(0.8f, 0.8f);

    public override Task Play(CutsceneSet set) => Task.CompletedTask;

    public override bool PlayOnField(IFieldCast cast) => cast.ApproachBody(Actor, Offset);
}

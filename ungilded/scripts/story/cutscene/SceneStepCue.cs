using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Plays one step of the scene the map keeps for this beat (<see cref="World.MapScene"/>). Field only.</summary>
[GlobalClass]
public partial class SceneStepCue : StageCue
{
    [Export] public StringName Step { get; set; } = "";

    /// <summary>Seconds the line waits for it, with <see cref="StageCue.Wait"/>. A step that sets its own length goes by that.</summary>
    [Export] public float Seconds { get; set; }

    public override float FieldSeconds => Seconds;

    public override float SecondsOn(IFieldCast cast) => cast.StepSeconds(Step) is > 0f and var own ? own : Seconds;

    public override Task Play(CutsceneSet set) => Task.CompletedTask;

    public override bool PlayOnField(IFieldCast cast) => cast.PlayStep(Step);
}

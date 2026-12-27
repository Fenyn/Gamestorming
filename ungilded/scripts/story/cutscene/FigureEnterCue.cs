using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Brings an actor who waits off the field's paths in to the place the map gives them (<see cref="Ungilded.World.FieldFigure"/>).</summary>
[GlobalClass]
public partial class FigureEnterCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";

    /// <summary>Seconds the walk in takes. For one with a pace of its own (<see cref="Ungilded.World.FieldFigure.EnterSpeed"/>) only how
    /// long a line with <see cref="StageCue.Wait"/> waits.</summary>
    [Export] public float Seconds { get; set; } = 2f;

    public override float FieldSeconds => Seconds;

    public override bool PlayOnField(IFieldCast cast) => cast.Enter(Actor, Seconds);
}

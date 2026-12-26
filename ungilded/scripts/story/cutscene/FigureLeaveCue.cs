using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Fades an actor of the field out for good.</summary>
[GlobalClass]
public partial class FigureLeaveCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";

    /// <summary>Seconds the fade takes.</summary>
    [Export] public float Seconds { get; set; } = 2f;

    public override float FieldSeconds => Seconds;

    public override bool PlayOnField(IFieldCast cast) => cast.Leave(Actor, Seconds);
}

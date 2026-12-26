using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Moves the field's light to another look of its stage, over the lines that follow.</summary>
[GlobalClass]
public partial class LightCue : StageCue
{
    /// <summary>An entry of the stage's <see cref="Ungilded.Terrain.TerrainStage.Looks"/>.</summary>
    [Export] public string Look { get; set; } = "";
    [Export] public float Seconds { get; set; } = 8f;

    public override float FieldSeconds => Seconds;

    public override bool PlayOnField(IFieldCast cast) => cast.Light(Look, Seconds);
}

using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Runs white light along the grooves of the symbol on the wall, on a set or the field.</summary>
[GlobalClass]
public partial class SigilCue : StageCue
{
    /// <summary>Share of the grooves the light has filled at the end.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float Strength { get; set; } = 1f;

    [Export] public float Seconds { get; set; } = 3f;

    public override Task Play(CutsceneSet set)
    {
        set.Sigil?.Fill(Strength, Seconds);
        return Task.CompletedTask;
    }

    public override bool PlayOnField(IFieldCast cast) => cast.FillSigil(Strength, Seconds);
}

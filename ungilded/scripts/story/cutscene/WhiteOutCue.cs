using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>White light, or another <see cref="Color"/>, covers the screen under the dialogue box, and stays. The director plays it, because the
/// overlay is its own; the line cannot be left before the white is full.</summary>
[GlobalClass]
public partial class WhiteOutCue : StageCue
{
    [Export] public Color Color { get; set; } = Colors.White;

    [Export] public float Seconds { get; set; } = 2f;

    /// <summary>Seconds the field waits once the colour is full, with <see cref="StageCue.Wait"/>.</summary>
    [Export] public float Holds { get; set; }

    public override float FieldSeconds => Holds > 0f ? Seconds + Holds : 0f;

    public override Task Play(CutsceneSet set) => Task.CompletedTask;
}

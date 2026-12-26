using System.Threading.Tasks;
using Godot;
using Godot.Collections;

namespace Ungilded.Story.Cutscene;

/// <summary>Cuts the view to black in one frame with a <see cref="BlackCut"/>, stages <see cref="Behind"/>
/// while nothing shows, and brings the view back. The cue ends when the view is back.</summary>
[GlobalClass]
public partial class BlackCutCue : StageCue
{
    [Export] public PackedScene? Cut { get; set; }

    /// <summary>Played in the black. Their delays count from the end of it, as the view comes back.</summary>
    [Export] public Array<StageCue> Behind { get; set; } = new();

    public override async Task Play(CutsceneSet set)
    {
        if (Cut?.Instantiate() is not BlackCut cut) return;
        set.AddChild(cut);
        await cut.Strike();
        set.PlayAlong(Behind);
        await cut.Lift();
        cut.QueueFree();
    }
}

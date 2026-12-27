using System.Threading.Tasks;
using Godot;
using Godot.Collections;

namespace Ungilded.Story.Cutscene;

/// <summary>Cuts the view to black in one frame with a <see cref="BlackCut"/>, stages <see cref="Behind"/>
/// while nothing shows, and brings the view back. The cue ends when the view is back.
/// The director plays it on the walkable field, because the black that stays is its own.</summary>
[GlobalClass]
public partial class BlackCutCue : StageCue
{
    [Export] public PackedScene? Cut { get; set; }

    /// <summary>Played in the black. Their delays count from the end of it, as the view comes back.</summary>
    [Export] public Array<StageCue> Behind { get; set; } = new();

    /// <summary>On the walkable field: whose picture the blow lands on, and the pixel of it, from the top left, unflipped.</summary>
    [Export] public StringName Actor { get; set; } = "";
    [Export] public Vector2I Pixel { get; set; }

    /// <summary>Seconds of black on the walkable field. It stays up when the cue is over.</summary>
    [Export] public float Holds { get; set; }

    public override float FieldSeconds => Holds;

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

using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>An actor shakes where it stands.</summary>
[GlobalClass]
public partial class ShiverCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";

    [Export] public float Seconds { get; set; } = 1f;

    public override Task Play(CutsceneSet set)
    {
        set.Actor(Actor).Shiver(Seconds);
        return Task.CompletedTask;
    }
}

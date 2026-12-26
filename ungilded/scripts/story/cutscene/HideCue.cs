using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Takes an actor off the set, as when it has gone out by a door.</summary>
[GlobalClass]
public partial class HideCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";

    public override IEnumerable<StringName> People => [Actor];

    public override Task Play(CutsceneSet set)
    {
        set.Actor(Actor).Visible = false;
        return Task.CompletedTask;
    }
}

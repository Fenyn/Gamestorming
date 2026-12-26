using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>From this line on, <see cref="Actor"/> is the one who speaks as <see cref="Speaker"/>, for a name that several
/// people share. Field only.</summary>
[GlobalClass]
public partial class VoiceCue : StageCue
{
    [Export] public string Speaker { get; set; } = "";
    [Export] public StringName Actor { get; set; } = "";

    public override Task Play(CutsceneSet set) => Task.CompletedTask;

    public override bool PlayOnField(IFieldCast cast) => cast.Voice(Speaker, Actor);
}

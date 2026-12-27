using System.Threading.Tasks;
using Godot;
using Ungilded.Audio;

namespace Ungilded.Story.Cutscene;

/// <summary>Goes over to another score of the sound bank in the middle of a scene.</summary>
[GlobalClass]
public partial class MusicCue : StageCue
{
    [Export] public string Score { get; set; } = "";

    /// <summary>Seconds the change takes.</summary>
    [Export] public float Seconds { get; set; } = 2f;

    public override Task Play(CutsceneSet set)
    {
        SoundBoard.Instance?.EnterScene(Score, seconds: Seconds);
        return Task.CompletedTask;
    }

    public override bool PlayOnField(IFieldCast cast)
    {
        SoundBoard.Instance?.EnterScene(Score, seconds: Seconds);
        return true;
    }
}

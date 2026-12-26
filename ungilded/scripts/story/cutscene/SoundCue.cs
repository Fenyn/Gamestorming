using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Plays one sound of a moment, such as two cups that touch.</summary>
[GlobalClass]
public partial class SoundCue : StageCue
{
    [Export] public AudioStream? Sound { get; set; }

    public override bool Passing => true;

    public override Task Play(CutsceneSet set)
    {
        var player = new AudioStreamPlayer { Stream = Sound, Bus = "Effects" };
        set.AddChild(player);
        player.Finished += player.QueueFree;
        player.Play();
        return Task.CompletedTask;
    }
}

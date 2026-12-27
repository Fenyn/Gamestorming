using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Plays one sound of a moment, such as two cups that touch.</summary>
[GlobalClass]
public partial class SoundCue : StageCue
{
    [Export] public AudioStream? Sound { get; set; }

    /// <summary>Louder or softer than the file, in dB.</summary>
    [Export] public float VolumeDb { get; set; }

    /// <summary>Seconds it takes to fade when the talk goes on before the sound is over. 0 lets it play to its end.</summary>
    [Export] public float FadeSeconds { get; set; }

    public override bool Passing => true;

    public override float FieldSeconds => (float)(Sound?.GetLength() ?? 0.0);

    public override Task Play(CutsceneSet set)
    {
        PlayUnder(set);
        return Task.CompletedTask;
    }

    /// <summary>Play the sound on a player of its own under <paramref name="host"/>.</summary>
    public AudioStreamPlayer PlayUnder(Node host)
    {
        var player = new AudioStreamPlayer { Stream = Sound, Bus = "Effects", VolumeDb = VolumeDb };
        host.AddChild(player);
        player.Finished += player.QueueFree;
        player.Play();
        return player;
    }
}

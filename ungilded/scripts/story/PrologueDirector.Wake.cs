using System.Threading.Tasks;
using Godot;
using Ungilded.Combat;
using Ungilded.Story.Cutscene;

namespace Ungilded.Story;

/// <summary>A field that opens on the party lying unconscious (<see cref="PrologueBeat.PartyAsleep"/>). The black
/// lifts on them. With a wake sequence its <see cref="LieCue"/>s wake them between the lines. Without one
/// they open their eyes and get up in turn.</summary>
public partial class PrologueDirector
{
    /// <summary>The heroes in the order they wake.</summary>
    [Export] public Godot.Collections.Array<StringName> Sleepers { get; set; } = new() { "player", "friend" };

    [Export] public float WakeFadeSeconds { get; set; } = 2.5f;

    /// <summary>Seconds they lie still once the black is up.</summary>
    [Export] public float AsleepSeconds { get; set; } = 1.4f;

    /// <summary>Seconds a hero lies with open eyes before he stands.</summary>
    [Export] public float AwakeSeconds { get; set; } = 1.3f;

    /// <summary>Seconds a hero stands before the next one stirs, or before the player has the party.</summary>
    [Export] public float RiseSeconds { get; set; } = 1.6f;

    private async Task WakeParty(IFieldStage stage, DialogueSequence? sequence)
    {
        var cast = stage.Cast;
        cast?.StandAbreast();
        foreach (var id in Sleepers) cast?.Lie(id, LyingPose.Unconscious);
        stage.FrameDialogue();
        Letterbox.ShowBars();
        await Fade.FadeOut(WakeFadeSeconds);
        await Pause(AsleepSeconds);
        if (sequence != null) await PlayFieldLines(stage, sequence, story: true);
        else
            foreach (var id in Sleepers)
            {
                cast?.Lie(id, LyingPose.Awake);
                await Pause(AwakeSeconds);
                cast?.Lie(id, LyingPose.None);
                await Pause(RiseSeconds);
            }
        foreach (var id in Sleepers) cast?.Lie(id, LyingPose.None);
        Letterbox.HideBars();
        stage.ReleaseDialogue();
    }

    private async Task Pause(float seconds) => await ToSignal(GetTree().CreateTimer(seconds), SceneTreeTimer.SignalName.Timeout);
}

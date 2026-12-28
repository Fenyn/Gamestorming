using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story;

/// <summary>The one cut from the field to a fight, shared by roamer fights and story fights, and
/// the reveal of the fight's board.</summary>
public partial class PrologueDirector
{
    /// <summary>Field to black at the end of a contact.</summary>
    [Export] public float LeadInBlackSeconds { get; set; } = 0.1f;

    /// <summary>Black to a fight's board. The fight's intro starts as the black starts to go.</summary>
    [Export] public float FightRevealSeconds { get; set; } = 0.4f;

    /// <summary>Await the field's <paramref name="contact"/> (the party and the creatures hold still,
    /// the camera pushes toward the contact point under the flash and the battle cut), bring the
    /// black up over <see cref="LeadInBlackSeconds"/> and give the camera back behind it. The park,
    /// the fight and its restarts follow as before. The fight's <paramref name="music"/> starts at once.</summary>
    private async Task LeadIn(IFieldStage stage, Task contact, string music)
    {
        Audio.SoundBoard.Instance?.MeetFight(music);
        await contact;
        await Fade.FadeIn(LeadInBlackSeconds);
        stage.ReleaseDialogue();
    }

    /// <summary>Take the black off the prepared board over <see cref="FightRevealSeconds"/> and start
    /// <paramref name="run"/> at once, so its intro plays under the fade. Completes with the fight.</summary>
    private async Task<EncounterOutcome> RevealAndRun(System.Func<Task<EncounterOutcome>> run)
    {
        var reveal = Fade.FadeOut(FightRevealSeconds);
        var outcome = await run();
        await reveal;
        return outcome;
    }
}

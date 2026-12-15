using System.Threading.Tasks;

namespace Ungilded.Tutorial.Encounters;

/// <summary>The beat after a won fight, before anything the script plays after the win.</summary>
internal sealed partial class EncounterStage
{
    /// <summary>True shows the short Victory banner after a win.</summary>
    public bool VictoryBanner { get; init; }

    /// <summary>Wait for the last death dust, then show the short Victory banner. Nothing when the
    /// runner has the banner off.</summary>
    public Task CelebrateWin() => VictoryBanner ? Scene.CelebrateVictory(Token) : Task.CompletedTask;
}

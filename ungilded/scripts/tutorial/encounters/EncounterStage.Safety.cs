namespace Ungilded.Tutorial.Encounters;

/// <summary>The safety net's house rules for this fight (<see cref="SafetyNet"/>). Null plays the
/// rules as written.</summary>
internal sealed partial class EncounterStage
{
    public SafetyNet? Net { get; init; }

    /// <summary>This fight's loss shows the script's own defeat screen, so the Defeat banner stays off.</summary>
    public void SkipDefeatBanner() => Scene.DefeatBannerEnabled = false;
}

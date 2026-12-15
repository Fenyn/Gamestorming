using System.Threading.Tasks;
using PF2e.Core;
using Ungilded.Content;

namespace Ungilded.Tutorial.Encounters;

/// <summary>
/// Encounter 4's threshold lines (spec section 3), for the taught fight and the free one alike: the
/// half-HP line at half the Sewer Tyrant's HP, the quarter lines at a quarter or when the last Dire
/// Sewer Rat falls, whichever comes first. Each plays once with its log row; combat keeps going while
/// the box shows.
/// </summary>
internal sealed class TyrantBarks
{
    private const float HalfShare = 0.5f;
    private const float QuarterShare = 0.25f;

    private readonly EncounterStage _s;
    private readonly ICharacter[] _direRats;
    private bool _halfFired, _quarterFired;

    private TyrantBarks(EncounterStage stage)
    {
        _s = stage;
        _direRats = new[] { stage.Enemy(PrologueMaps.DireRatNorthAnchor), stage.Enemy(PrologueMaps.DireRatSouthAnchor) };
    }

    /// <summary>Register the lines on the stage's hooks.</summary>
    public static void Arm(EncounterStage stage)
    {
        var barks = new TyrantBarks(stage);
        var tyrant = stage.Enemy(PrologueMaps.TyrantAnchor);
        stage.Hooks.OnHpBelow(tyrant, HalfShare, () => { barks.Half(); return Task.CompletedTask; });
        stage.Hooks.OnHpBelow(tyrant, QuarterShare, () => { barks.Quarter(); return Task.CompletedTask; });
        stage.Hooks.OnDamageTaken((unit, _) =>
        {
            if (System.Array.IndexOf(barks._direRats, unit) >= 0 && System.Array.TrueForAll(barks._direRats, IsDown)) barks.Quarter();
            return Task.CompletedTask;
        });
    }

    private void Half()
    {
        if (_halfFired) return;
        _halfFired = true;
        _s.Scene.AppendLog(Encounter4Script.HalfLog);
        if (_s.Lines.HalfHp != null) _ = _s.Dialogue.Play(_s.Lines.HalfHp);
    }

    private void Quarter()
    {
        if (_quarterFired) return;
        _quarterFired = true;
        _s.Scene.AppendLog(Encounter4Script.QuarterLog);
        if (_s.Lines.QuarterHp != null) _ = _s.Dialogue.Play(_s.Lines.QuarterHp);
    }

    private static bool IsDown(ICharacter c) => c.Health == null || c.Health.IsDead || c.Health.CurrentHP <= 0;
}

using System.Linq;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>The dice panel's rolls, from the engine to the board event each one belongs to.</summary>
public partial class CombatScene
{
    private RollDirector? _rolls;

    private void WatchRolls(CombatSession session)
    {
        StopWatchingRolls();
        _rolls = new RollDirector((Ungilded.UI.CenterRoll)_dice, _log, session.Runtime!.Events, GetTree(),
            name => session.Team1.Concat(session.Team2).FirstOrDefault(unit => unit.Name == name), () => _presenter.CancellationToken, () => _presenter.ClearPopups())
        {
            Placement = GetNode<RollPlacement>("%RollPlacement"), Units = () => session.Team1.Concat(session.Team2), BoardMoment = () => _presenter.BoardMoment,
        };
        _presenter.DamageApplied += _rolls.NoteDamage;
        _rolls.WatchHealing(session.Team1.Concat(session.Team2));
        WatchStudies(session, _rolls);
    }

    private void StopWatchingRolls()
    {
        StopWatchingStudies();
        if (_rolls == null) return;
        if (_presenter != null) _presenter.DamageApplied -= _rolls.NoteDamage;
        _rolls.Dispose();
        _rolls = null;
    }
}

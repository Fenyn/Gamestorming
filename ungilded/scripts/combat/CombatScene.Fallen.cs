using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>Party heroes who go down or die in this fight.</summary>
public partial class CombatScene
{
    /// <summary>The share of a moment's time while every hero is on autobattle.</summary>
    [Export(PropertyHint.Range, "0.2,1,0.05")] public float AutobattleMomentShare { get; set; } = 0.6f;

    private readonly HashSet<ICharacter> _partyHeroes = new(), _deadBefore = new();

    /// <summary>The party heroes who died in this fight.</summary>
    public IReadOnlyList<UI.FallenHero> DiedHere => _partyHeroes.Where(hero => hero.Health?.IsDead == true && !_deadBefore.Contains(hero))
        .Select(hero => new UI.FallenHero(hero.Name, UI.UnitPortraits.For(hero.Id, ""), _logBridge?.KillerOf(hero) ?? "")).ToList();

    private void WatchFallen(CombatSetup setup)
    {
        _partyHeroes.Clear();
        _deadBefore.Clear();
        foreach (var (unit, _) in setup.Party)
        {
            if (unit.CreatureStats != null) continue;
            _partyHeroes.Add(unit);
            if (unit.Health?.IsDead == true) _deadBefore.Add(unit);
        }
        var moment = GetNode<FallenMoment>("%FallenMoment");
        moment.Pace = MomentPace;
        var cards = GetNode<BoardCardPresenter>("%BoardCardPresenter");
        var readout = GetNode<UI.TileReadout>("%TileReadout");
        moment.Holding = on =>
        {
            if (on) cards.Hold(); else cards.Release();
            readout.Held = on;
        };
        _presenter.Fallen = moment;
        _presenter.IsPartyHero = _partyHeroes.Contains;
    }

    private float MomentPace()
    {
        float pace = PresentationPace / NormalPace;
        if (_encounter.Session is not { } session) return pace;
        var commanded = session.Team1.Where(hero => session.CanCommand(hero) && hero.Health?.IsDead != true).ToList();
        return commanded.Count > 0 && commanded.All(session.IsAiToggled) ? pace * AutobattleMomentShare : pace;
    }
}

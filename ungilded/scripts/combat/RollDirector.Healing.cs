using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>Healing with dice. The engine reports it while its action resolves and the board plays it later, so each
/// report waits here for its board event.</summary>
internal sealed partial class RollDirector
{
    private readonly List<HealingEvent> _healed = new();
    private readonly List<ICharacter> _patients = new();

    internal void WatchHealing(IEnumerable<ICharacter> units)
    {
        foreach (var unit in units.Where(unit => unit.Health != null))
        {
            unit.Health!.OnHealed += NoteHealed;
            _patients.Add(unit);
        }
    }

    private void StopWatchingHealing()
    {
        foreach (var unit in _patients) if (unit.Health != null) unit.Health.OnHealed -= NoteHealed;
        _patients.Clear();
        _healed.Clear();
    }

    private void NoteHealed(HealingEvent healing)
    {
        if (healing.DiceRolls is { Count: > 0 }) _healed.Add(healing);
    }

    /// <summary>Give healing with no roll of its own (a potion, Battle Medicine) one from the dice behind it. A spell
    /// brings its own. Healing with no dice stays off the panel.</summary>
    private void MatchHealing(BattleEvent evt)
    {
        if (evt.Type != BattleEventType.Healed || evt.Target == null) return;
        // A spell's event carries all it healed, the report only what the creature's maximum left room for.
        bool spell = Match(evt) != null;
        var healing = _healed.FirstOrDefault(h => h.Target == evt.Target && (spell || h.Amount == evt.IntValue));
        if (healing == null) return;
        _healed.Remove(healing);
        if (spell) return;
        var rolled = RollDamage.Healing(healing);
        // The log and the number over the creature say what the panel says. The HP bar follows the event's outcome.
        evt.IntValue = rolled.Amount;
        string action = evt.Outcomes.Select(outcome => outcome.Action?.Action?.ActionName).FirstOrDefault(name => !string.IsNullOrEmpty(name)) ?? "";
        if (action.StartsWith("Use ", StringComparison.Ordinal)) action = action[4..];
        var healer = evt.Source ?? evt.Target;
        var roll = new CombatRoll("", 0, "", 0, "DC", 0, nameof(DegreeOfSuccess.Success))
        {
            HasDie = false, Word = "Healed", EnemyRoll = healer.TeamId != 1,
            Card = new RollCard(_log.Cards.Side(healer.Name), _log.Cards.Side(evt.Target.Name), action),
        };
        Add(new Entry { Roll = roll, Context = _log.LastTitle, Source = evt.Source, Target = evt.Target, Healing = rolled, Spell = true });
    }
}

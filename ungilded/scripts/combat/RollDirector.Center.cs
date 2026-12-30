using System.Linq;
using PF2e.Core;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>Where a roll plays, and what its line in the log will say once the board has played it.</summary>
internal sealed partial class RollDirector
{
    /// <summary>One place for everything an action rolls, clear of the fighters it names.</summary>
    private void PlaceRoll(Entry entry)
    {
        _placedFor = entry.Place?.Row;
        var action = _entries.Where(other => other == entry || other.Place?.Row == _placedFor).ToList();
        var named = Units().Where(unit => entry.Context.Contains(unit.Name, System.StringComparison.Ordinal)).ToList();
        var target = entry.Target ?? entry.Strike?.Defender ?? named.LastOrDefault();
        Placement.Place(target, action.SelectMany(other => new[] { other.Source, other.Target }).OfType<ICharacter>().Concat(named).Distinct().ToList());
    }

    /// <summary>The damage or healing prints with its roll. The board's own line takes its place as the blow lands.</summary>
    private void Expect(Entry entry, RollDamage? damage)
    {
        if (entry.Place is not { } place || !_dice.AnimationsEnabled || damage is not { Amount: > 0 }
            || (entry.Target ?? entry.Strike?.Defender) is not { } target) return;
        _log.Expect(place, entry.Healing != null
            ? new LogDetail($"{target.Name} regains {damage.Amount} HP.", 5)
            : new LogDetail($"{target.Name} takes {damage.Amount}{(damage.Types.Length > 0 && !damage.Types.Contains(',') ? " " + damage.Types : "")} damage.", 0,
                Damage: entry.Result == null ? null : DamageRoll.From(entry.Result)));
    }
}

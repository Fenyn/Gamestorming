using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;

namespace Ungilded.Combat;

/// <summary>Hits whose damage comes after the action's other Strikes have played (Double Slice, Swipe, a monster's
/// paired attacks). The damage still belongs to the line of its own hit.</summary>
internal sealed partial class RollDirector
{
    private readonly List<Entry> _owed = new();

    private void Owe(Entry entry)
    {
        if (entry.Strike is { Hit: true, SuppressDamageDelivery: true } && !_owed.Contains(entry)) _owed.Add(entry);
    }

    private Entry? OwedFor(BattleEvent evt)
    {
        if (_owed.LastOrDefault(entry => ReferenceEquals(entry.Strike!.DamageResult, evt.Damage)) is { } own) return own;
        // Hits that combine their damage deliver it in one event, on the last of them.
        return evt.Damage?.Cause is DamageCause.Strike or DamageCause.Unspecified
            ? _owed.LastOrDefault(entry => entry.Strike!.Attacker == evt.Source && entry.Strike.Defender == evt.Target) : null;
    }

    /// <summary>The damage of <paramref name="entry"/> has played: its own, or one sum for every hit on that target.</summary>
    private void Settle(Entry entry, DamageResult? damage)
    {
        bool own = entry.Strike != null && ReferenceEquals(entry.Strike.DamageResult, damage);
        _owed.RemoveAll(owed => owed == entry
            || !own && owed.Strike!.Attacker == entry.Strike?.Attacker && owed.Strike.Defender == entry.Strike?.Defender);
    }
}

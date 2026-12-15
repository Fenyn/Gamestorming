using System.Collections.Generic;
using System.Linq;
using PF2e.Data;

namespace Ungilded.Combat;

/// <summary>
/// The combat log row of one persistent damage tick, as labels and values: each damage type on the blow with its
/// damage after defences, what temporary HP absorbed, then the HP pair.
///   "The Friend  Bleed 2  HP 15 → 13"
///   "The Friend  Bleed 2  Acid 0  Temp 1  HP 15 → 14"
/// The amounts are the damage dealt, so a tick that reaches 0 HP keeps them in full while the HP pair stops at 0.
/// </summary>
internal static class PersistentTickRow
{
    internal const string Gap = "  ";

    /// <summary>The damage popup's and the inspect card's label for temporary HP.</summary>
    private const string TempLabel = "Temp";

    internal static string Format(string name, DamageResult tick, int hpBefore, int hpAfter)
    {
        var values = Parts(tick).Select(part => $"{part.Type} {part.Amount}").ToList();
        if (tick.TempHpAbsorbed > 0) values.Add($"{TempLabel} {tick.TempHpAbsorbed}");
        return $"{name}{Gap}{string.Join(Gap, values)}{Gap}HP {hpBefore} → {hpAfter}";
    }

    /// <summary>
    /// Every damage type on the tick with its damage after defences and before temporary HP
    /// (<see cref="DamageResult.DamageAfterDefenses"/>), a type the defences stopped included at 0. The blow's main
    /// type leads, then the others in the order its effect components list them, then any left in enum order.
    /// </summary>
    internal static IReadOnlyList<(DamageType Type, int Amount)> Parts(DamageResult tick)
    {
        var pools = tick.DamageAfterDefenses;
        if (pools == null || pools.Count == 0) return new[] { (tick.DamageType, tick.TotalDamage + tick.TempHpAbsorbed) };
        var order = new List<DamageType> { tick.DamageType };
        foreach (var component in tick.EffectComponents ?? new List<DamageEffectComponent>())
            if (!order.Contains(component.Type)) order.Add(component.Type);
        foreach (var type in pools.Keys.OrderBy(type => type))
            if (!order.Contains(type)) order.Add(type);
        return order.Where(pools.ContainsKey).Select(type => (type, pools[type])).ToList();
    }
}

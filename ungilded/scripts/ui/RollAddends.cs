using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Combat;

namespace Ungilded.UI;

/// <summary>One modifier with an icon of its own on the roll panel.</summary>
public readonly record struct RollAddend(string Icon, int Value);

/// <summary>What the panel shows beside a d20. <see cref="Base"/> and the <see cref="Own"/> values sum to exactly what
/// the engine added to the die, so they fly into it. <see cref="Other"/> is what moved the AC or DC the roll meets,
/// signed for the roller: it is no part of the total, so it only flashes.</summary>
public sealed record RollAddends(int Base, IReadOnlyList<RollAddend> Own, IReadOnlyList<RollAddend> Other)
{
    public static readonly RollAddends None = new(0, Array.Empty<RollAddend>(), Array.Empty<RollAddend>());

    /// <summary>The most icons beside a face.</summary>
    private const int MostIcons = 2;

    public int Sum => Base + Own.Sum(own => own.Value);

    /// <summary>True when something joins the die.</summary>
    public bool Joins => Sum != 0 || Own.Count > 0;

    /// <summary>A modifier with no icon, or past the largest two, stays in the base. So does everything in a roll
    /// whose names the engine did not send.</summary>
    /// <param name="hasIcon">Whether the panel has an icon under a name.</param>
    public static RollAddends Of(CombatRoll roll, Func<string, bool> hasIcon)
    {
        if (!roll.HasDie) return None;
        var own = Largest(roll.Breakdown.Roll, hasIcon);
        return new(roll.Total - roll.Die - own.Sum(addend => addend.Value), own,
            Largest(roll.Breakdown.Defense.Select(modifier => modifier.Negated), hasIcon));
    }

    private static IReadOnlyList<RollAddend> Largest(IEnumerable<ModifierChip> modifiers, Func<string, bool> hasIcon)
        => modifiers.Select(modifier => new RollAddend(IconOf(modifier, hasIcon), modifier.Value))
            .Where(addend => addend.Icon.Length > 0 && addend.Value != 0)
            .OrderByDescending(addend => Math.Abs(addend.Value)).Take(MostIcons).ToArray();

    private static string IconOf(ModifierChip modifier, Func<string, bool> hasIcon)
    {
        bool Named(string part) => modifier.Label.Contains(part, StringComparison.OrdinalIgnoreCase);
        string name = modifier.Label == "MAP" ? RollIcons.MultipleAttack
            : modifier.Label is "Range" or "Volley" ? RollIcons.Range
            : Named("off-guard") ? "offguard"
            : Named("cover") ? RollIcons.Cover
            : Named("shield") ? RollIcons.Shield
            : modifier.IconKey.Length > 0 ? modifier.IconKey : modifier.Label;
        return hasIcon(name) ? name : "";
    }
}

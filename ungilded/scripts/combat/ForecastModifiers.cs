using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Utilities;

namespace Ungilded.Combat;

/// <summary>
/// The forecast's modifier line. Each entry reads as its effect on the acting creature's chance:
/// the actor's own modifiers keep their sign and the other side's flip, so a target's off-guard AC -2
/// reads "Off-guard (Prone) +2". The actor's entries come first, then the target's.
/// Every line reads the breakdown Core computed for the forecast, the same one the real roll uses.
/// </summary>
internal static class ForecastModifiers
{
    /// <summary>A Strike, bomb or spell attack: the attack modifiers, then the target's AC modifiers.</summary>
    internal static IReadOnlyList<ModifierChip> Attack(ICharacter attacker, ICharacter target, AttackPreviewData data)
        => ModifierBreakdown.FromEngine(attacker, data.AttackModifiers).Select(m => Named(m, data))
            .Concat(ModifierBreakdown.FromEngine(target, data.DefenseModifiers).Select(m => Named(m, data).Negated))
            .ToList();

    /// <summary>Names what Core's fixed labels leave out: which attack the MAP is for, which range increment,
    /// and the ally that completes a flank. The value is unchanged.</summary>
    private static ModifierChip Named(ModifierChip chip, AttackPreviewData data) => chip.Label switch
    {
        "MAP" when data.AttackOrdinal > 1 => chip with { Label = $"MAP ({Ordinal(data.AttackOrdinal)} attack)" },
        "Range" when data.RangeIncrement > 1 => chip with { Label = $"Range ({Ordinal(data.RangeIncrement)} increment)" },
        "Off-guard (Flanking)" when !string.IsNullOrEmpty(data.FlankingAlly) => chip with { Label = $"Off-guard (Flanking with {data.FlankingAlly})" },
        _ => chip,
    };

    private static string Ordinal(int n) => n switch { 2 => "2nd", 3 => "3rd", _ => $"{n}th" };

    /// <summary>A skill check: MAP and the check modifiers, then the DC's modifiers flipped.</summary>
    internal static IReadOnlyList<ModifierChip> Check(ICharacter actor, ICharacter target, SkillCheckPreviewData data)
        => ModifierBreakdown.FromEngine(actor, data.CheckModifiers)
            .Concat(ModifierBreakdown.FromEngine(target, data.DCModifiers).Select(m => m.Negated))
            .ToList();

    /// <summary>The target rolls: the caster's DC modifiers are the actor's own, the target's save
    /// modifiers flip.</summary>
    internal static IReadOnlyList<ModifierChip> Save(ICharacter caster, ICharacter target, SavePreviewData data)
        => ModifierBreakdown.FromEngine(caster, data.DCModifiers)
            .Concat(ModifierBreakdown.FromEngine(target, data.SaveModifiers).Select(m => m.Negated))
            .ToList();
}

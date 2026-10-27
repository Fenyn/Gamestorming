using System.Collections.Generic;
using System.Linq;
using PF2e.CharacterComponents;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;

namespace Ungilded.Combat;

/// <summary>
/// Labels the modifiers the engine applies to a roll as chips. Core picks the entries for each roll
/// (<see cref="AttackPreviewData.AttackModifiers"/>, <see cref="SkillCheckPreviewData.CheckModifiers"/>, a log
/// line's <see cref="RollLogBreakdown"/>), so the values always sum to the engine's own total. A condition
/// names itself with its value, and a granted condition names its source in parentheses. Nothing here
/// changes a number.
/// </summary>
internal static class ModifierBreakdown
{
    /// <summary>The distance the strike pipeline measures, altitude included when the host registers it.</summary>
    internal static float DistanceFeet(ICharacter a, ICharacter b)
    {
        var anchorA = AreaCalculator.WorldToGridAnchor(a.Position, a.TileWidth);
        var anchorB = AreaCalculator.WorldToGridAnchor(b.Position, b.TileWidth);
        int tiles = EncounterRuntime.Of(a)?.Spatial.GetCharacterAltitudeFeet is { } altitude
            ? AreaCalculator.GetPF2eDistance(anchorA, a.TileWidth, altitude(a), anchorB, b.TileWidth, altitude(b))
            : AreaCalculator.GetPF2eDistance(anchorA, a.TileWidth, anchorB, b.TileWidth);
        return tiles * PF2eRules.FeetPerTile;
    }

    /// <summary>The non-zero modifiers on <paramref name="stat"/> after PF2e stacking. A null context
    /// reads the contextless modifiers, as the engine does for tooltips, checks and saves.</summary>
    internal static List<ModifierChip> Applied(ICharacter owner, StatType stat, ModifierContext? context,
        IEnumerable<ConditionModifier>? extra = null)
        => ModifierExplanation.Explain(owner, stat, context, extra).Select(m => Chip(owner, m)).ToList();

    /// <summary>Chips for a breakdown the engine already stacked for one roll, such as
    /// <see cref="AttackPreviewData.AttackModifiers"/>. Each condition entry names its condition on
    /// <paramref name="owner"/>; a null owner keeps every entry's own source.</summary>
    internal static List<ModifierChip> FromEngine(ICharacter? owner, IEnumerable<ConditionModifier>? applied)
    {
        var entries = applied ?? Enumerable.Empty<ConditionModifier>();
        return owner == null
            ? entries.Select(m => new ModifierChip(m.Source ?? "Other", m.Value)).ToList()
            : ModifierExplanation.Link(owner, entries).Select(m => Chip(owner, m)).ToList();
    }

    /// <summary>The roll side and the defence side of a resolved roll's log breakdown.</summary>
    internal static RollBreakdown FromLog(RollLogBreakdown roll)
        => new(FromEngine(roll.Roller, roll.RollModifiers), FromEngine(roll.Defender, roll.DefenseModifiers));

    private static ModifierChip Chip(ICharacter owner, AppliedModifier applied)
    {
        if (applied.Condition is not { } instance) return new ModifierChip(applied.Modifier.Source ?? "Other", applied.Value);
        var root = applied.GrantedBy ?? instance;
        string label = ConditionMarks.Label(owner, instance);
        if (applied.GrantedBy != null) label += $" ({ConditionMarks.Name(root.Definition)})";
        return new ModifierChip(label, applied.Value, ConditionMarks.IconKey(root));
    }
}

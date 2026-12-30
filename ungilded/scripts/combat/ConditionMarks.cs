using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Conditions;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>A unit's conditions as icon marks for the rail, the party chips and the hover card, most
/// urgent first, so a short row still shows what stops a unit acting or moving.</summary>
public static class ConditionMarks
{
    private static readonly Condition[] Priority =
    {
        Condition.Dying, Condition.Wounded, Condition.Doomed, Condition.Petrified, Condition.Unconscious, Condition.Paralyzed, Condition.Restrained,
        Condition.Grabbed, Condition.Immobilized, Condition.Stunned, Condition.Prone,
    };

    /// <summary>One mark per condition as it applies (<see cref="PF2e.CharacterComponents.ConditionTracker.DistinctKey"/>).</summary>
    public static ConditionMarkView[] For(ICharacter character)
        => character.Conditions?.GetDistinctConditions()
            .OrderBy(c => Rank(c.Definition.Condition))
            .ThenBy(c => Name(c.Definition))
            .Select(c => new ConditionMarkView(IconKey(c), Label(character, c),
                c.Definition.HasValue ? c.Value : 0, Description(c)))
            .Concat(BrokenArmor(character)).ToArray() ?? BrokenArmor(character);

    /// <summary>Marks for conditions at the values given, not the tracker's current ones: the
    /// conditions the board has shown so far (<see cref="ShownConditions"/>), one entry per condition as it
    /// applies. A valued condition at 0 has ended and gets no mark.</summary>
    public static ConditionMarkView[] For(IEnumerable<(ConditionInstance Instance, int Value)> shown)
        => shown
            .Where(s => s.Instance?.Definition != null)
            .Where(s => s.Instance.PersistentDamage != null || !s.Instance.Definition.HasValue || s.Value > 0)
            .OrderBy(s => Rank(s.Instance.Definition.Condition))
            .ThenBy(s => Name(s.Instance.Definition))
            .Select(s => new ConditionMarkView(IconKey(s.Instance), Label(s.Instance, s.Value),
                s.Instance.Definition.HasValue ? s.Value : 0, Description(s.Instance)))
            .ToArray();

    /// <summary>A mark while the armor the unit wears is broken, else none.</summary>
    public static ConditionMarkView[] BrokenArmor(ICharacter character)
        => PF2e.Utilities.ItemRules.BrokenArmorPenalty(character.Equipment?.WornArmor) is > 0 and var penalty
            ? new[] { new ConditionMarkView("brokenarmor", "Broken armor", 0, $"-{penalty} to AC until the armor is repaired. A rest repairs it.") }
            : Array.Empty<ConditionMarkView>();

    /// <summary>The marks of a unit's gear in a fight: broken armor, and a held weapon without a shot.</summary>
    public static ConditionMarkView[] Gear(ICharacter character)
        => PF2e.Actions.ReloadAction.HeldNeedsLoading(character) && PF2e.Actions.ReloadAction.HeldLoader(character) is { } weapon
            ? [.. BrokenArmor(character), new ConditionMarkView("unloaded", "Unloaded", 0, ReloadsLeft(weapon))]
            : BrokenArmor(character);

    /// <summary>"Crossbow: 1 Reload before the next shot."</summary>
    internal static string ReloadsLeft(PF2e.Equipment.WeaponInstance weapon)
        => $"{weapon.ItemName}: {weapon.Reload - weapon.ReloadProgress} {(weapon.Reload - weapon.ReloadProgress == 1 ? "Reload" : "Reloads")} before the next shot.";

    /// <summary>What an affliction's stage does and its next save; for the rest, the condition's rules.</summary>
    private static string Description(ConditionInstance instance)
        => AfflictionLabels.Of(instance) is { } affliction ? AfflictionLabels.Hover(affliction) : instance.Definition.Description ?? "";

    private static string Label(ConditionInstance instance, int value)
    {
        if (instance.PersistentDamage != null) return instance.DisplayLabel;
        var definition = instance.Definition;
        return definition.HasValue && value > 0 ? $"{Name(definition)} {value}" : Name(definition);
    }

    /// <summary>"Off-Guard" reads "Off-guard", the case the rest of the UI uses.</summary>
    public static string Name(ConditionDefinition definition)
    {
        var name = definition.DisplayName.ToCharArray();
        for (int i = 1; i < name.Length; i++)
            if (name[i - 1] == '-') name[i] = char.ToLowerInvariant(name[i]);
        return new string(name);
    }

    /// <summary>The name with the effective value the engine applies: "Frightened 1".</summary>
    public static string Label(ICharacter owner, ConditionInstance instance)
    {
        if (instance.PersistentDamage != null) return instance.DisplayLabel;
        var definition = instance.Definition;
        int value = owner.Conditions?.GetConditionValue(definition) ?? instance.Value;
        return definition.HasValue && value > 0 ? $"{Name(definition)} {value}" : Name(definition);
    }

    public static string IconKey(ConditionInstance instance)
        => instance.PersistentDamage?.DamageType.ToString() ?? instance.Definition.Condition.ToString();

    private static int Rank(Condition condition)
    {
        int index = Array.IndexOf(Priority, condition);
        return index < 0 ? Priority.Length : index;
    }

    public static IEnumerable<string> Labels(ICharacter character) => For(character).Select(m => m.Label);
}

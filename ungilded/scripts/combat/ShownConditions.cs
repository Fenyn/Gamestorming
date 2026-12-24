using System.Collections.Generic;
using PF2e.CharacterComponents;
using PF2e.Conditions;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>
/// The conditions the board has shown for each unit, one entry per condition as it applies
/// (<see cref="ConditionTracker.DistinctKey"/>): the applying application and its value. The engine changes a
/// condition while the action resolves, before its roll and hit play; the runner reports each change in the
/// applying value as a ConditionApplied, ConditionRemoved or ConditionValueChanged after the action's own
/// events, and an application that does not apply plays nothing. The turn rows read this snapshot so a mark
/// appears when its event plays. At a turn edge every queued change has played, so <see cref="Sync"/> copies
/// the tracker there. The inspect card keeps reading the tracker.
/// </summary>
public sealed class ShownConditions
{
    private readonly Dictionary<ICharacter, Dictionary<object, (ConditionInstance Instance, int Value)>> _shown = new();
    private readonly Dictionary<ICharacter, ConditionMarkView[]> _armor = new();

    /// <summary>Copy the unit's conditions as they apply now.</summary>
    public void Sync(ICharacter unit)
    {
        var shown = new Dictionary<object, (ConditionInstance, int)>();
        if (unit.Conditions != null)
            foreach (var applying in unit.Conditions.GetDistinctConditions())
                if (ConditionTracker.DistinctKey(applying) is { } key) shown[key] = (applying, applying.Value);
        _shown[unit] = shown;
        _armor[unit] = ConditionMarks.BrokenArmor(unit);
    }

    /// <summary>Apply one presented condition event. False for any other event.</summary>
    public bool Apply(BattleEvent evt)
    {
        if (evt.Type is not (BattleEventType.ConditionApplied or BattleEventType.ConditionRemoved
            or BattleEventType.ConditionValueChanged) || evt.Target is not { } unit) return false;
        _armor[unit] = ConditionMarks.BrokenArmor(unit);
        var instance = evt.Get<ConditionInstance>(ConditionEventKeys.Instance);
        if (instance == null || (evt.Get<object>(ConditionEventKeys.Key) ?? ConditionTracker.DistinctKey(instance)) is not { } key)
        {
            Sync(unit);
            return true;
        }
        if (!_shown.TryGetValue(unit, out var shown)) _shown[unit] = shown = new Dictionary<object, (ConditionInstance, int)>();
        if (evt.Type == BattleEventType.ConditionRemoved) shown.Remove(key);
        else shown[key] = (instance, evt.IntValue ?? instance.Value);
        return true;
    }

    /// <summary>The unit's shown conditions as marks; the tracker's when nothing was recorded.</summary>
    public ConditionMarkView[] For(ICharacter unit)
        => _shown.TryGetValue(unit, out var shown)
            ? [.. ConditionMarks.For(shown.Values), .. _armor.GetValueOrDefault(unit) ?? []]
            : ConditionMarks.For(unit);

    /// <summary>True when the board shows the condition on the unit; the tracker decides when nothing was recorded.</summary>
    public bool Has(ICharacter unit, Condition condition)
    {
        if (!_shown.TryGetValue(unit, out var shown)) return unit.Conditions?.HasCondition(condition) == true;
        foreach (var (instance, _) in shown.Values)
            if (instance.Definition?.Condition == condition) return true;
        return false;
    }

    public void Clear() { _shown.Clear(); _armor.Clear(); }
}

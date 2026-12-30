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
/// the tracker there. The cards read the same marks from the unit's badges.
/// </summary>
public sealed class ShownConditions
{
    private readonly Dictionary<ICharacter, Dictionary<object, (ConditionInstance Instance, int Value)>> _shown = new();
    private readonly Dictionary<ICharacter, ConditionMarkView[]> _gear = new();

    /// <summary>Copy the unit's conditions as they apply now.</summary>
    public void Sync(ICharacter unit)
    {
        var shown = new Dictionary<object, (ConditionInstance, int)>();
        if (unit.Conditions != null)
            foreach (var applying in unit.Conditions.GetDistinctConditions())
                if (ConditionTracker.DistinctKey(applying) is { } key) shown[key] = (applying, applying.Value);
        _shown[unit] = shown;
        _gear[unit] = ConditionMarks.Gear(unit);
    }

    /// <summary>Copy the marks of the unit's gear as they are now. True when one came, went or changed.</summary>
    public bool SyncGear(ICharacter unit)
    {
        if (!_shown.ContainsKey(unit)) return false;
        var now = ConditionMarks.Gear(unit);
        if (_gear.GetValueOrDefault(unit) is { } before && System.Linq.Enumerable.SequenceEqual(before, now)) return false;
        _gear[unit] = now;
        return true;
    }

    /// <summary>Apply one presented condition event. False for any other event.</summary>
    public bool Apply(BattleEvent evt)
    {
        if (evt.Type is not (BattleEventType.ConditionApplied or BattleEventType.ConditionRemoved
            or BattleEventType.ConditionValueChanged) || evt.Target is not { } unit) return false;
        _gear[unit] = ConditionMarks.Gear(unit);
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

    /// <summary>What the rules give and take at 0 HP shows with the fall, a moment after the bar gets there. The events that
    /// follow name the same conditions again. False when nothing changed.</summary>
    public bool AtHp(ICharacter unit, int hp)
    {
        if (unit.Conditions == null || !_shown.TryGetValue(unit, out var shown)) return false;
        var now = new Dictionary<object, ConditionInstance>();
        foreach (var applying in unit.Conditions.GetDistinctConditions())
            if (Falls(applying) && ConditionTracker.DistinctKey(applying) is { } key) now[key] = applying;
        bool changed = false;
        if (hp <= 0)
        {
            foreach (var (key, applying) in now) changed |= shown.TryAdd(key, (applying, applying.Value));
            return changed;
        }
        foreach (var (key, (instance, _)) in new List<KeyValuePair<object, (ConditionInstance Instance, int Value)>>(shown))
            if (Falls(instance) && instance.Definition.Condition != Condition.Prone && !now.ContainsKey(key)) changed |= shown.Remove(key);
        return changed;
    }

    private static bool Falls(ConditionInstance instance)
        => instance.Definition?.Condition is Condition.Dying or Condition.Unconscious or Condition.Prone;

    /// <summary>The unit's shown conditions as marks; the tracker's when nothing was recorded.</summary>
    public ConditionMarkView[] For(ICharacter unit)
        => _shown.TryGetValue(unit, out var shown)
            ? [.. ConditionMarks.For(shown.Values), .. _gear.GetValueOrDefault(unit) ?? []]
            : ConditionMarks.For(unit);

    /// <summary>True when the board shows the condition on the unit; the tracker decides when nothing was recorded.</summary>
    public bool Has(ICharacter unit, Condition condition)
    {
        if (!_shown.TryGetValue(unit, out var shown)) return unit.Conditions?.HasCondition(condition) == true;
        foreach (var (instance, _) in shown.Values)
            if (instance.Definition?.Condition == condition) return true;
        return false;
    }

    public void Clear() { _shown.Clear(); _gear.Clear(); }
}

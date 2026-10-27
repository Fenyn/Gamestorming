using PF2e.Conditions;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>The character's active stance, read from its own Stance condition. Needs no encounter.</summary>
internal static class StanceState
{
    internal static bool IsIn(ICharacter actor, string stanceId)
    {
        var stance = ConditionDatabase.Instance?.Stance;
        if (stance == null || actor.Conditions == null) return false;
        var instances = actor.Conditions.GetConditionInstances(stance);
        return instances is { Count: > 0 } && instances[0].CustomData is { } data
            && data.TryGetValue(PF2e.Utilities.StanceRules.StanceIdKey, out object? id) && id as string == stanceId;
    }
}

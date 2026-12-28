using System.Collections.Generic;
using PF2e.Actions;
using PF2e.Core;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>What a SpellCast or ActionUsed event tells the presenter beyond who casts at whom.</summary>
public static class SpellCastKeys
{
    public const string Spell = SpellCastEventKeys.Action;
    public const string Targets = SpellCastEventKeys.Targets;
    public const string Aim = SpellCastEventKeys.Aim;
    public const string Ability = AbilityEventKeys.Id;

    /// <summary>Names the ability of an ActionUsed event by its stable id.</summary>
    public static Dictionary<string, object> For(BaseAction action)
    {
        var extra = new Dictionary<string, object> { [Ability] = ActionIdentity.Of(action) };
        if (action is DragonsRageBreathAction { AimedAt: { } aim }) extra[AbilityEventKeys.Aim] = aim;
        return extra;
    }

    public static Dictionary<string, object> For(SpellCastAction spell, IReadOnlyList<ICharacter>? targets, PF2eVec? aim)
    {
        var extra = new Dictionary<string, object> { [Spell] = spell };
        if (targets is { Count: > 0 }) extra[Targets] = new List<ICharacter>(targets);
        if (aim.HasValue) extra[Aim] = aim.Value;
        return extra;
    }
}

using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.ActionSystem;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;

namespace Ungilded.Combat;

/// <summary>
/// Tells a lost action from a spent one. The rules layer only keeps what is left, so this remembers
/// which extra action pools were already empty as the hero's turn began.
/// </summary>
internal sealed class TurnActionsTracker
{
    private const string BasePoolId = "Base";
    private static readonly TraitCollection StrideTraits = new StrideAction().Traits;
    private static readonly TraitCollection StrikeTraits = new StrikeAction().Traits;

    private readonly HashSet<string> _seen = new();
    private int _extraLost;
    private ICharacter? _owner;

    public void Begin(ICharacter character)
    {
        _owner = character;
        _seen.Clear();
        _extraLost = 0;
        foreach (var pool in Extras(character))
        {
            _seen.Add(pool.PoolId);
            _extraLost += pool.MaxActions - pool.ActionsRemaining;
        }
    }

    public TurnActionsView View(ICharacter character)
    {
        if (character.Actions is not { } actions) return new();
        bool owner = ReferenceEquals(character, _owner);
        // A pool gained mid-turn starts empty and pays out next turn, so it shows only once it holds an action.
        var extras = Extras(character).Where(p => p.ActionsRemaining > 0 || owner && _seen.Contains(p.PoolId)).ToArray();
        if (owner) foreach (var pool in extras) _seen.Add(pool.PoolId);

        int extraReady = extras.Sum(p => p.ActionsRemaining);
        int extraLost = owner ? Math.Min(_extraLost, extras.Sum(p => p.MaxActions) - extraReady) : 0;
        bool hero = character.CreatureStats == null;
        int lost = hero && owner ? Math.Max(0, PF2eRules.BaseActionPoolSize - actions.MaxBaseActions) : 0;
        var (note, hover) = Note(character, lost + extraLost, extras);
        return new()
        {
            Ready = actions.BaseActionsRemaining,
            Spent = Math.Max(0, actions.MaxBaseActions - actions.BaseActionsRemaining),
            Lost = lost,
            ExtraReady = extraReady,
            ExtraLost = extraLost,
            ExtraSpent = extras.Sum(p => p.MaxActions) - extraReady - extraLost,
            ExtraStrides = extras.Any(p => p.CanUseForAction(StrideTraits)),
            ExtraStrikes = extras.Any(p => p.CanUseForAction(StrikeTraits)),
            ExtraAnything = extras.Any(p => p.ActionsRemaining > 0 && p.Restriction == null && p.CustomRestriction == null),
            Note = note,
            NoteHover = hover,
            Reaction = ActiveCharacterView.ReactionOf(character),
        };
    }

    private static IEnumerable<ActionPool> Extras(ICharacter character)
        => character.Actions?.ActivePools.Where(p => p.PoolId != BasePoolId && p.MaxActions > 0) ?? [];

    private static (string Note, string Hover) Note(ICharacter character, int lost, ActionPool[] extras)
    {
        if (lost > 0)
        {
            // Stunned drops as it takes actions, so only slowed is still there to read.
            int slowed = character.Conditions?.GetConditionValue(Condition.Slowed) ?? 0;
            string cause = slowed >= lost ? $"Slowed {slowed}" : $"Stunned {lost}";
            return (cause, $"{(lost == 1 ? "1 action" : $"{lost} actions")} lost this turn.");
        }
        if (extras.FirstOrDefault() is not { } pool) return ("", "");
        var allowed = pool.Restriction?.RequiredTraits?.Where(t => t != null).Select(t => t.DisplayName.ToLowerInvariant()).ToArray() ?? [];
        return (pool.DisplayName, allowed.Length == 0 ? "1 extra action this turn."
            : $"1 extra action this turn, for {string.Join(" or ", allowed)} actions only.");
    }
}

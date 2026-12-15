using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Equipment;

namespace Ungilded.Combat;

/// <summary>
/// Carried elixirs on the player action surface: one Items entry per elixir the actor holds, drunk
/// at once as a self action (1 action, manipulate). The drink itself is the engine's
/// <see cref="AdministerElixirAction"/>, run through the skill executor's self-action path, so the
/// heal it applies is presented the way every other heal is. Feeding an adjacent ally is not offered.
/// </summary>
internal static class ElixirActions
{
    internal const string IdPrefix = "elixir:";

    internal static bool IsElixirId(string id) => id.StartsWith(IdPrefix, StringComparison.Ordinal);

    internal static string IdFor(string itemId) => IdPrefix + itemId;

    /// <summary>The drink action for the elixir this entry id names, when the actor carries it.</summary>
    internal static AdministerElixirAction? Resolve(ICharacter actor, string id)
    {
        if (!IsElixirId(id)) return null;
        string itemId = id[IdPrefix.Length..];
        if ((actor.Equipment?.Consumables?.GetCount(itemId) ?? 0) <= 0) return null;
        var elixir = AlchemicalItems.FindElixir(itemId);
        return elixir == null ? null : new AdministerElixirAction(elixir);
    }

    /// <summary>One entry per elixir the actor carries, with the count left as its badge.</summary>
    internal static List<SkillEntryView> GetEntries(ICharacter actor)
    {
        var list = new List<SkillEntryView>();
        var inventory = actor.Equipment?.Consumables;
        if (inventory == null) return list;
        int actions = actor.Actions?.TotalActionsRemaining ?? 0;
        foreach (string itemId in inventory.ItemIds.ToList())
        {
            var elixir = AlchemicalItems.FindElixir(itemId);
            if (elixir == null) continue;
            var action = new AdministerElixirAction(elixir);
            int left = action.GetRemaining(actor);
            bool castable = action.CanPerform(actor);
            list.Add(new SkillEntryView
            {
                ActionId = IdFor(itemId),
                IsCharacterAbility = true,
                Group = ActionMenuGroup.Items,
                Name = action.ActionName,
                ActionCost = action.ActionCostCount,
                CostText = $"{action.ActionCostCount}a",
                Targeting = TargetingKind.SelfArea,
                Castable = castable,
                BadgeText = $"[x{left}]",
                Description = Describe(elixir),
                UnavailableReason = castable ? "" : UnavailableReason(actor, action, left, actions),
            });
        }
        return list;
    }

    private static string UnavailableReason(ICharacter actor, AdministerElixirAction action, int left, int actions)
    {
        if (left <= 0) return action.GetValidationErrorMessage(actor);
        if (actions < action.ActionCostCount) return CombatantQuery.NeedsActionsReason(action.ActionCostCount, actions);
        return action.GetValidationErrorMessage(actor);
    }

    /// <summary>"Drink: regain 1d6 HP." from the elixir's own effects.</summary>
    internal static string Describe(ConsumableDefinition elixir)
    {
        var parts = new List<string>();
        foreach (var effect in elixir.Effects)
        {
            if (effect.Kind != ConsumableEffectKind.HealHitPoints) continue;
            string amount = string.IsNullOrEmpty(effect.DiceFormula) ? effect.Amount.ToString() : effect.DiceFormula;
            parts.Add($"regain {amount} HP");
        }
        return parts.Count == 0 ? $"Drink {elixir.Name}." : $"Drink: {string.Join(", ", parts)}.";
    }
}

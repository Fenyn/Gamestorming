using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using Ungilded.Combat;

namespace Ungilded.Content;

/// <summary>One line of a hero's bag.</summary>
/// <param name="Usable">False for an item that only a fight has a use for.</param>
public sealed record BagItem(string Id, string Name, int Count, string Fact, bool Usable);

/// <summary>
/// Carried items outside a fight: what a hero's bag holds, drinking an elixir and handing an item
/// over. The heal is the engine's (<see cref="ConsumableEffectResolver"/>), without the actions and
/// reach a fight asks for. An elixir of life's 10 minute bonus against afflictions is not kept:
/// nothing outside a fight counts it down.
/// </summary>
public static class FieldItems
{
    /// <summary>The hero's items, elixirs first.</summary>
    public static IReadOnlyList<BagItem> Bag(ICharacter hero)
    {
        var inventory = hero.Equipment?.Consumables;
        if (inventory == null) return Array.Empty<BagItem>();
        return inventory.ItemIds.Where(id => inventory.GetCount(id) > 0)
            .Select(id => new BagItem(id, NameOf(id), inventory.GetCount(id), FactOf(id), Heal(id) != null))
            .OrderByDescending(item => item.Usable).ToList();
    }

    public static int CountOf(ICharacter hero, string itemId) => hero.Equipment?.Consumables?.GetCount(itemId) ?? 0;

    /// <summary>True when the item would heal this hero now.</summary>
    public static bool CanUse(string itemId, ICharacter target)
        => Heal(itemId) != null && target.Health is { IsDead: false } health && health.CurrentHP < health.MaxHP
           && !AdministerElixirAction.CannotIngest(target);

    /// <summary>The most HP the item can restore to this hero.</summary>
    public static int MostHealing(string itemId, ICharacter target)
    {
        if (Heal(itemId) is not { } heal) return 0;
        int most = DiceFormula.TryParse(heal.DiceFormula ?? "", out var dice) ? dice.GetMaximum() : heal.Amount;
        return Math.Min(most, target.Health.MaxHP - target.Health.CurrentHP);
    }

    /// <summary>The holder's item goes to <paramref name="target"/>. Returns the HP restored, or null
    /// with nothing spent when it can't be used.</summary>
    public static int? Use(ICharacter holder, string itemId, ICharacter target)
    {
        if (CountOf(holder, itemId) <= 0 || !CanUse(itemId, target)) return null;
        // The engine's dice and healing events belong to a runtime; no fight provides one here.
        using var runtime = new EncounterRuntime();
        using var binding = runtime.Enter();
        int healed = ConsumableEffectResolver.Apply(target, AlchemicalItems.FindElixir(itemId)).HpHealed;
        holder.Equipment.Consumables.TryConsume(itemId);
        return healed;
    }

    /// <summary>False for the alchemist's own vials, which nobody else can work.</summary>
    public static bool CanGive(string itemId) => itemId is not (AlchemicalItems.VersatileVialId or AlchemicalItems.QuickVialId);

    /// <summary>Hand over one of the item. It keeps its lifetime.</summary>
    public static bool Give(ICharacter from, string itemId, ICharacter to)
    {
        if (!CanGive(itemId) || ReferenceEquals(from, to) || to.Equipment?.Consumables is not { } bag) return false;
        if (from.Equipment?.Consumables?.TryConsume(itemId, out var lifetime) != true) return false;
        bag.Add(itemId, 1, lifetime);
        return true;
    }

    private static ConsumableEffectDefinition? Heal(string itemId)
        => AlchemicalItems.FindElixir(itemId)?.Effects.FirstOrDefault(e => e.Kind == ConsumableEffectKind.HealHitPoints);

    private static string NameOf(string itemId)
        => AlchemicalItems.FormulaFor(itemId)?.Name ?? AlchemicalItems.FindBomb(itemId)?.Name ?? itemId;

    private static string FactOf(string itemId)
    {
        if (Heal(itemId) is { } heal)
            return $"Restores {(string.IsNullOrEmpty(heal.DiceFormula) ? heal.Amount.ToString() : heal.DiceFormula)} HP";
        return AlchemicalItems.FindBomb(itemId) is { } bomb ? BombActions.Describe(bomb) : "";
    }
}

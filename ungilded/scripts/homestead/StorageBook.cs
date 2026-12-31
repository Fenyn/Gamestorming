using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Freeplay;

namespace Ungilded.Homestead;

/// <summary>One kind of item in the storage.</summary>
public sealed record StoredView(string Item, string Name, StorageTab Tab, SlotView Slot, string Bulk, string Gain);

/// <summary>What the storage holds, and what can be done with it.</summary>
public sealed class StorageBook(HomesteadState state, HomesteadOffers offers, Func<string, string> name, Func<string, StorageTab> tab)
{
    private const string Known = "Known", Morning = "Ready in the morning", NoTrader = "No trader today", Busy = "In use", Runes = "Runes";

    public string Load => state.StorageText;
    public bool Over => state.StorageIsFull;
    public float Share => state.StorageLimit == 0 ? 1f : (float)state.StoredBulk / state.StorageLimit;

    public IReadOnlyList<StoredView> Read() => state.Items.Where(item => item.Value > 0 && state.IsStored(item.Key))
        .Select(item => new StoredView(item.Key, name(item.Key), tab(item.Key), new(offers.IconOf(item.Key), item.Value), LootCounts.BulkText(state.BulkOf(item.Key)), HomesteadState.GainText(state.FoodIn(item.Key))))
        .OrderBy(item => item.Tab).ThenBy(item => item.Name).ToList();

    public IReadOnlyList<OfferView> ActsFor(string item)
    {
        var acts = new List<OfferView>();
        int count = state.Count(item);
        if (state.SellPrice(item) is { } price)
            acts.Add(new("Sell", "", null, [offers.Gold(price)], OneOrAll(count, state.HasTrader, n => state.Sell(item, n)), state.HasTrader ? "" : NoTrader));
        bool runes = HomesteadState.HasRunes(item);
        if (state.PartsOf(item) is { } parts)
            acts.Add(new("Break down", "", null, runes ? [] : [offers.Amount(parts.Item, parts.Count)], OneOrAll(count, !runes, n => state.BreakDown(item, n)), runes ? Runes : ""));
        if (state.ResearchPrice(item) is { } cost) acts.Add(ResearchOf(item, cost.Cost, cost.Gold));
        if (state.CanDiscard(item)) acts.Add(new("Throw away", "", null, [], OneOrAll(count, true, n => state.Discard(item, n))));
        return acts;
    }

    private OfferView ResearchOf(string item, IReadOnlyDictionary<string, int> cost, int gold)
    {
        const string word = "Research", gives = "Blueprint";
        if (HomesteadState.HasRunes(item)) return new(word, gives, null, [], [new(word, false, () => { })], Runes);
        if (state.KnowsBlueprintOf(item)) return new(word, gives, null, [], [new(word, false, () => { })], Known);
        if (state.Research is { } id) return new(word, gives, null, [], [new(word, false, () => { })], GearLoot.Parse(item)?.Id == id ? Morning : Busy);
        var needs = offers.Costs(cost, gold);
        if (!state.HasWorkshop) needs.Insert(0, offers.MissingWorkshop);
        return new(word, gives, null, needs, [new(word, state.CanResearch(item), () => state.StartResearch(item))]);
    }

    private static OfferAct[] OneOrAll(int count, bool works, Action<int> act)
        => count > 1 ? [new("1", works, () => act(1)), new($"All {count}", works, () => act(count))] : [new("1", works, () => act(1))];
}

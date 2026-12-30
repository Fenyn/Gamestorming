using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Freeplay;

namespace Ungilded.Homestead;

/// <summary>What stored gear is good for: gold from a trader, material, or a blueprint that the smithy makes copies from.</summary>
public sealed partial class HomesteadState
{
    private const int CopperPerGold = 100;
    private const string ShieldGroup = "shield";

    private GearTrade Trade => Buildings.Data.Gear;

    /// <summary>The equipment id whose blueprint is known in the morning, or null.</summary>
    public string? Research { get; private set; }

    public bool HasWorkshop => Buildings[Trade.Workshop].Stage > 0;

    public bool HasTrader => HasShop || CartIsHere;

    /// <summary>The blueprints that the smithy can copy, by name.</summary>
    public IEnumerable<GearPiece> Copies => Buildings[Buildings.Data.Forge].Stage == 0 ? []
        : GearCatalog.All.Where(piece => Roster.KnowsBlueprint(piece.Id)).OrderBy(piece => piece.Name);

    /// <summary>What a trader pays for one, or null for an item nobody buys. Whether a trader is here is <see cref="HasTrader"/>.</summary>
    public int? SellPrice(string item)
    {
        if (GearLoot.Parse(item) is { } gear) return HasShop ? GoldFor(gear, Trade.ShopRate) + RuneGold(gear, Trade.ShopRunes) : GoldFor(gear, Trade.CartRate) + RuneGold(gear, Trade.CartRunes);
        return Market.Buys.TryGetValue(item, out int price) ? price : null;
    }

    /// <summary>The printed price at so much gold for a gold piece. Gear without a price is worth 1.</summary>
    private static int GoldFor(GearLoot gear, int rate) => Math.Max(1, (int)Math.Round((gear.Item?.PriceCopper ?? 0) * (double)rate / CopperPerGold, MidpointRounding.AwayFromZero));

    /// <summary>What the trading post pays for a plain piece, built or not.</summary>
    public int PostPrice(string id) => GoldFor(new(id), Trade.ShopRate);

    private int RuneGold(GearLoot gear, double share) => (int)Math.Round((gear.Potency + gear.Striking + gear.RuneIds.Length) * Trade.RunePrice * share, MidpointRounding.AwayFromZero);

    /// <summary>A piece with runes can be sold, but not taken apart, so that its runes are not lost.</summary>
    public static bool HasRunes(string item) => GearLoot.Parse(item) is { Plain: false };

    private string MaterialOf(GearLoot gear)
    {
        if (Trade.ByItem.TryGetValue(gear.Id, out string? own) || Trade.ByItem.TryGetValue(gear.Item?.Name ?? "", out own)) return own;
        string? group = gear.Item is not { } item ? null : item.IsShield ? ShieldGroup : item.IsArmor ? item.ArmorGroup : item.WeaponGroup;
        return group != null && Trade.ByGroup.TryGetValue(group.ToLowerInvariant(), out string? material) ? material : Trade.Material;
    }

    private static Dictionary<string, int> Some(string item, int count) => new() { [item] = count };

    /// <summary>What a copy takes. The gold is what the trading post pays for it, so no copy sells at a profit.</summary>
    public (IReadOnlyDictionary<string, int> Cost, int Gold) CopyPrice(string id)
        => new GearLoot(id) is var gear ? (Some(MaterialOf(gear), Trade.CraftPerBulk * gear.Size), PostPrice(id)) : default;

    public bool CanCopy(string id) => Buildings[Buildings.Data.Forge].Stage > 0 && Roster.KnowsBlueprint(id) && CopyPrice(id) is var price && Has(price.Cost, price.Gold);

    /// <summary>Make a piece of gear from its blueprint.</summary>
    public bool Copy(string id)
    {
        if (!CanCopy(id)) return false;
        var (cost, gold) = CopyPrice(id);
        Pay(cost, gold);
        Add(new GearLoot(id).Key, 1);
        return true;
    }

    /// <summary>What one breaks down into, or null for anything but gear.</summary>
    public (string Item, int Count)? PartsOf(string item) => GearLoot.Parse(item) is { Item: not null } gear ? (MaterialOf(gear), gear.Size) : null;

    public bool BreakDown(string item, int count)
    {
        if (count <= 0 || Count(item) < count || HasRunes(item) || PartsOf(item) is not { } parts) return false;
        Add(item, -count);
        Add(parts.Item, parts.Count * count);
        return true;
    }

    /// <summary>What research takes, the piece itself counted, or null for anything but gear.</summary>
    public (IReadOnlyDictionary<string, int> Cost, int Gold)? ResearchPrice(string item)
    {
        if (GearLoot.Parse(item) is not { Item: not null } gear || GearCatalog.Find(gear.Id) == null) return null;
        var cost = Some(item, 1);
        cost[MaterialOf(gear)] = Math.Max(Trade.ResearchLeast, Trade.ResearchPerBulk * gear.Size);
        return (cost, GoldFor(gear, Trade.CartRate));
    }

    public bool KnowsBlueprintOf(string item) => GearLoot.Parse(item) is { } gear && Roster.KnowsBlueprint(gear.Id);

    public bool CanResearch(string item) => HasWorkshop && Research == null && !HasRunes(item) && !KnowsBlueprintOf(item) && ResearchPrice(item) is { } price && Has(price.Cost, price.Gold);

    /// <summary>Take a piece apart to learn how it is made. Its blueprint is known in the morning.</summary>
    public bool StartResearch(string item)
    {
        if (!CanResearch(item)) return false;
        var (cost, gold) = ResearchPrice(item)!.Value;
        Pay(cost, gold);
        Research = GearLoot.Parse(item)!.Id;
        return true;
    }

    private void FinishResearch()
    {
        if (Research is not { } id) return;
        Research = null;
        Roster.LearnBlueprint(id);
        _news.Add($"Blueprint: {new GearLoot(id).Name}");
    }

    private void RestoreResearch(string? id, Action<string>? log)
    {
        Research = string.IsNullOrEmpty(id) ? null : id;
        if (Research == null || GearCatalog.All.Count == 0 || GearCatalog.Find(Research) != null) return;
        log?.Invoke($"the research of the unknown gear '{Research}' was dropped");
        Research = null;
    }
}

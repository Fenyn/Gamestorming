using System.Collections.Generic;
using PF2e.Equipment;

namespace Ungilded.Content;

/// <summary>Who pockets what a chest holds.</summary>
public enum LootHolder
{
    Player,
    Friend,
}

/// <summary>What one field chest holds: the chest spot's id (its beat field), a rules item by its
/// catalogue id, how many, who takes it, and the line that says so. Plain data.</summary>
public sealed record ChestLoot(string Chest, string ItemId, int Count, LootHolder Holder, string FoundText);

/// <summary>
/// The chests of the sewer and the outer world, and their contents. The items are PF2e consumables the fights already
/// use; the names in the found line are what the ward calls them. A chest id with no row gives
/// nothing and says nothing.
/// </summary>
public static class ChestLoots
{
    /// <summary>The ward's names for the items a chest can hold: singular and plural, then the
    /// rules name in brackets.</summary>
    private static readonly Dictionary<string, (string One, string Many, string Rules)> Names = new()
    {
        [AlchemicalItems.ElixirOfLifeMinorId] = ("a cave-moss draught", "cave-moss draughts", "Elixir of Life, minor"),
        [AlchemicalItems.ElixirOfLifeLesserId] = ("a bone-setter's draught", "bone-setter's draughts", "Elixir of Life, lesser"),
        [AlchemicalItems.AcidFlaskLesserId] = ("an acid flask", "acid flasks", "Acid Flask, lesser"),
    };

    private static readonly Dictionary<string, ChestLoot> Chests = new()
    {
        ["chest_s1_alcove"] = Make("chest_s1_alcove", AlchemicalItems.ElixirOfLifeMinorId, 1, LootHolder.Player),
        ["chest_s2_east"] = Make("chest_s2_east", AlchemicalItems.ElixirOfLifeMinorId, 1, LootHolder.Player),
        ["chest_s3_corner"] = Make("chest_s3_corner", AlchemicalItems.AcidFlaskLesserId, 2, LootHolder.Friend),
        ["chest_s4_west"] = Make("chest_s4_west", AlchemicalItems.ElixirOfLifeMinorId, 1, LootHolder.Player),
        ["chest_s5_pocket"] = Make("chest_s5_pocket", AlchemicalItems.ElixirOfLifeMinorId, 2, LootHolder.Player),
        ["chest_s7_sump"] = Make("chest_s7_sump", AlchemicalItems.ElixirOfLifeLesserId, 1, LootHolder.Player),
        ["chest_s8_pocket"] = Make("chest_s8_pocket", AlchemicalItems.ElixirOfLifeMinorId, 2, LootHolder.Friend),
        ["chest_o1_dell"] = Make("chest_o1_dell", AlchemicalItems.ElixirOfLifeMinorId, 2, LootHolder.Player),
        ["chest_o2_hill"] = Make("chest_o2_hill", AlchemicalItems.ElixirOfLifeLesserId, 1, LootHolder.Player),
        ["chest_o2_pond"] = Make("chest_o2_pond", AlchemicalItems.AcidFlaskLesserId, 2, LootHolder.Friend),
        ["chest_o2_farm"] = Make("chest_o2_farm", AlchemicalItems.ElixirOfLifeMinorId, 2, LootHolder.Player),
        ["chest_o3_station"] = Make("chest_o3_station", AlchemicalItems.ElixirOfLifeMinorId, 2, LootHolder.Player),
        ["chest_o3_bank"] = Make("chest_o3_bank", AlchemicalItems.AcidFlaskLesserId, 2, LootHolder.Friend),
        ["chest_o7_den"] = Make("chest_o7_den", AlchemicalItems.ElixirOfLifeLesserId, 2, LootHolder.Player),
        ["chest_o8_graves"] = Make("chest_o8_graves", AlchemicalItems.ElixirOfLifeLesserId, 1, LootHolder.Player),
    };

    public static IReadOnlyDictionary<string, ChestLoot> All => Chests;

    public static bool TryGet(string chest, out ChestLoot loot) => Chests.TryGetValue(chest, out loot!);

    private static ChestLoot Make(string chest, string itemId, int count, LootHolder holder)
    {
        var (one, many, rules) = Names[itemId];
        string what = count == 1 ? one : $"{count} {many}";
        return new ChestLoot(chest, itemId, count, holder, $"Found {what} ({rules}).");
    }
}

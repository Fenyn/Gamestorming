using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace Ungilded.Freeplay;

/// <summary>Materials of one sort that a floor of a trip holds. A gathering spot gives its own of <paramref name="Items"/>.</summary>
/// <param name="Found">Lies in the hidden finds instead of the gathering spots. The rest of <paramref name="Count"/> is gathered.</param>
/// <param name="Guard">Which fight stands before it.</param>
public sealed record TripMaterial(string[] Items, int Count, int Found, TripGuard Guard = TripGuard.Any);

public enum TripGuard
{
    Any,
    /// <summary>The hardest one whose room has a spot for the material.</summary>
    Hardest,
    /// <summary>None: it lies in the room that only secret doors lead to.</summary>
    Secret,
}

/// <summary>What the last room of a place can hold once, to open another place.</summary>
/// <param name="Story">The story id that taking it home opens.</param>
/// <param name="Chances">By how many chests of the place were opened before. The last one goes on.</param>
public sealed record TripKey(string Item, string Story, double[] Chances);

/// <summary>A hidden way out of a room, by the id of its find. It stays open.</summary>
public sealed record TripTunnel(string Find, string Name, string Story);

/// <summary>Who waits in the last room of a place, instead of a chest.</summary>
/// <param name="Name">The creature.</param>
/// <param name="Pack">Those who stand with it, bought with the XP it leaves.</param>
/// <param name="Gold">Gold for the win. A blueprint comes with it.</param>
/// <param name="Exact">The pack stands there as listed, one creature for each name.</param>
/// <param name="First">What the first win gives besides.</param>
public sealed record TripBoss(string Name, string[] Pack, int Gold, bool Exact = false, TripFirstWin? First = null);

/// <summary>What a boss gives once. A party that loses the haul can win it again.</summary>
/// <param name="Story">The story id that taking it home opens.</param>
public sealed record TripFirstWin(IReadOnlyDictionary<string, int> Items, string Story);

/// <summary>Someone who lies in the boss's room once it is beaten, and joins when the party takes them home.</summary>
/// <param name="Story">The story event that brings the hero.</param>
public sealed record TripRescue(string Hero, string Story);

/// <summary>A place the party walks to.</summary>
/// <param name="Id">Names the place in the save, for its firsts.</param>
/// <param name="Theme">A theme of the dungeon generator.</param>
/// <param name="Rooms">The fewest and the most rooms.</param>
/// <param name="Level">The level of the monsters and of the skill checks. It never rises.</param>
/// <param name="Packs">Creatures that stand in a room together, by name.</param>
/// <param name="PacksBelow">Those of the floors under the first, or null for the same.</param>
/// <param name="Haul">What each floor holds.</param>
/// <param name="FindGold">Gold in the hidden finds of a floor.</param>
/// <param name="ChestGold">Gold in the chest.</param>
/// <param name="SecretGold">Gold in the room that only secret doors lead to.</param>
/// <param name="Boss">Null where the last room holds a chest. The theme has to agree.</param>
/// <param name="Stories">Any of these opens the place. Empty is open from the start.</param>
/// <param name="After">The id of the place whose boss has to be beaten first, or null.</param>
public sealed record TripPlace(string Id, string Name, string Theme, int Floors, int[] Rooms, int Level, string[][] Packs, TripMaterial[] Haul,
    int FindGold, int ChestGold, TripKey? Key, TripTunnel? Tunnel, TripBoss? Boss, string[] Stories, string? After = null,
    TripRescue? Rescue = null, int SecretGold = 0, string[][]? PacksBelow = null)
{
    public string[][] PacksOn(int floor) => floor > 0 && PacksBelow is { } below ? below : Packs;

    /// <param name="firsts">What the save has done before, with each boss it has beaten.</param>
    public bool IsOpen(IReadOnlySet<string> stories, IReadOnlySet<string> firsts)
        => (Stories.Length == 0 || Stories.Any(stories.Contains)) && (After == null || firsts.Contains(BossFirst(After)));

    public static string BossFirst(string place) => $"boss:{place}";
}

/// <summary>The level of a hero who joins.</summary>
public enum JoinLevel
{
    /// <summary>The average of the heroes already there, rounded down.</summary>
    Average,
    One,
}

/// <summary>The pages of the storage.</summary>
public enum StorageTab { All, Gear, Materials, Food, Supplies }

/// <param name="WhenOwned">Listed only once there is one.</param>
/// <param name="Bulk">In tenths: a light item is 1.</param>
/// <param name="Keep">Can't be left behind, sold or used up.</param>
/// <param name="Tab">Its page in the storage, or null for the page of its group.</param>
public sealed record StashItem(string Id, string Name, bool WhenOwned = false, int Bulk = 0, bool Keep = false, StorageTab? Tab = null);

/// <param name="Chance">That a fight against foes with gear leaves a piece of it.</param>
/// <param name="BlueprintChance">That a find is a blueprint nobody knows yet instead.</param>
/// <param name="Never">Parts and odd things that no trip finds.</param>
public sealed record GearRules(double Chance, double BlueprintChance, string[] Never);

public sealed record StashGroup(string Heading, StashItem[] Items, StorageTab Tab = StorageTab.Supplies);

/// <summary>The numbers of a save whose heroes live at home and keep their own level. Read from one JSON file.</summary>
/// <param name="HomeShare">The share of a fight's XP that the heroes who stayed at home get.</param>
/// <param name="RestDays">Days a beaten party can't go out.</param>
/// <param name="Potion">The stash item that holds the healing potions.</param>
/// <param name="Places">Where the west road leads, the nearest first.</param>
public sealed record TripRules(string[] StartHeroes, int LevelXp, double HomeShare, int RestDays, int LongRestHours, string Potion,
    JoinLevel Join, TripPlace[] Places, StashGroup[] Stash, GearRules Gear)
{
    private static readonly JsonSerializerOptions Json = new() { PropertyNamingPolicy = JsonNamingPolicy.CamelCase, Converters = { new JsonStringEnumConverter(JsonNamingPolicy.CamelCase) } };

    public static TripRules Parse(string json)
        => JsonSerializer.Deserialize<TripRules>(json, Json) ?? throw new JsonException("The trip data is empty.");

    public TripPlace Place(string id) => Places.First(place => place.Id == id);

    public bool HasPlace(string? id) => Places.Any(place => place.Id == id);

    private StashItem? Item(string id) => Stash.SelectMany(group => group.Items).FirstOrDefault(item => item.Id == id);

    /// <summary>The name of an item. One from a save that the game no longer has keeps its id.</summary>
    public string ItemName(string id) => GearLoot.Parse(id)?.Name ?? Item(id)?.Name ?? id;

    /// <summary>The Bulk of one item in tenths.</summary>
    public int BulkOf(string id) => GearLoot.Parse(id)?.Bulk ?? Item(id)?.Bulk ?? 0;

    /// <summary>The page of the storage that shows the item. One the game no longer has is among the supplies.</summary>
    public StorageTab TabOf(string id) => GearLoot.Is(id) ? StorageTab.Gear
        : Stash.FirstOrDefault(group => group.Items.Any(item => item.Id == id)) is { } home ? Item(id)!.Tab ?? home.Tab : StorageTab.Supplies;

    /// <summary>Whether the player can part with the item.</summary>
    public bool MayLeave(string id) => Item(id) is not { Keep: true };
}

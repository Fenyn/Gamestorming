using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Data;
using PF2e.Import;

namespace Ungilded.Freeplay;

/// <summary>A piece of gear that a pack or the storage counts. Its id carries the runes, so two of a kind with other runes stay apart.</summary>
/// <param name="Id">The equipment id, such as "longsword".</param>
/// <param name="Own">A hero's free starting weapon. It stays with that hero and never becomes an owned copy.</param>
public sealed record GearLoot(string Id, int Potency = 0, int Striking = 0, string Runes = "", bool Own = false)
{
    // A tool and a weapon can share an id, as the scythe does.
    private const string Found = "gear:", Starting = "own:";
    private const char Part = '|', Comma = ',';

    public bool Plain => Potency == 0 && Striking == 0 && Runes.Length == 0;
    public string[] RuneIds => Runes.Length == 0 ? [] : Runes.Split(Comma);
    public ImportedEquipment? Item => FreeplayWeaponInventory.Find(Id);

    public string Key => (Own ? Starting : Found) + Id + (Plain ? "" : $"{Part}{Potency}{Part}{Striking}{Part}{Runes}");

    public static bool Is(string key) => key.StartsWith(Found, StringComparison.Ordinal) || key.StartsWith(Starting, StringComparison.Ordinal);

    /// <summary>The gear an id names, or null for any other item.</summary>
    public static GearLoot? Parse(string key)
    {
        if (!Is(key)) return null;
        bool own = key.StartsWith(Starting, StringComparison.Ordinal);
        string[] parts = key[(own ? Starting : Found).Length..].Split(Part);
        if (parts[0].Length == 0) return null;
        return parts.Length == 4 && int.TryParse(parts[1], out int potency) && int.TryParse(parts[2], out int striking)
            ? new(parts[0], Math.Max(0, potency), Math.Max(0, striking), parts[3], own) : new(parts[0], Own: own);
    }

    public static GearLoot Of(FreeplayCarriedWeapon weapon) => new(weapon.Id, weapon.Potency, Math.Max(0, weapon.Striking - (int)StrikingRuneLevel.None), string.Join(Comma, weapon.Runes));

    /// <summary>What <see cref="FreeplayCarriedWeapon.Striking"/> holds for this piece.</summary>
    public int StrikingLevel => Striking + (int)StrikingRuneLevel.None;

    /// <summary>In tenths, as it is carried or stored. Armor that nobody wears has 1 Bulk more, or 1 in all when it is light.</summary>
    public int Bulk => Item is { } item ? (int)MathF.Round(item.Bulk * 10) is var printed && item.IsArmor ? printed < Whole ? Whole : printed + Whole : printed : 0;

    /// <summary>The whole Bulk that its materials and costs go by, at least 1.</summary>
    public int Size => Math.Max(1, (int)(Item?.Bulk ?? 0));

    private const int Whole = 10;

    public string Name
    {
        get
        {
            string name = Item?.Name ?? Presets.RosterFeats.Name(Id);
            string striking = Striking switch { 0 => "", 1 => "striking ", 2 => "greater striking ", _ => "major striking " };
            return Plain ? name : $"{(Potency > 0 ? $"+{Potency} " : "")}{striking}{name.ToLowerInvariant()}";
        }
    }
}

/// <summary>Items by id with their counts.</summary>
public static class LootCounts
{
    /// <summary>Change a count. One that falls to 0 leaves the list.</summary>
    public static void Change(this Dictionary<string, int> items, string id, int by)
    {
        int now = items.GetValueOrDefault(id) + by;
        if (now > 0) items[id] = now; else items.Remove(id);
    }

    /// <summary>What a pack shows for the Bulk of one item, given in tenths.</summary>
    public static string BulkText(int tenths) => tenths == 0 ? "-" : tenths < 10 ? "L" : $"{tenths / 10}";
}

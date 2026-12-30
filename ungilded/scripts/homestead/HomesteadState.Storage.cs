using System.Linq;
using Ungilded.Freeplay;

namespace Ungilded.Homestead;

/// <summary>How much the homestead holds. What comes home always gets in. While there is too much, nobody gathers, harvests or sets out.</summary>
public sealed partial class HomesteadState
{
    private const int Tenths = 10;

    /// <summary>Bulk that the ground, the chests and the buildings hold.</summary>
    public int StorageLimit => Buildings.Data.Storage + Buildings.Storage + Farm.Layout.Things.Sum(thing => Farm.Layout.KindOf(thing).Storage);

    /// <summary>The whole Bulk of all that is stored. Ten light items are 1.</summary>
    public int StoredBulk => StoredTenths / Tenths;

    private int StoredTenths => _items.Where(item => IsStored(item.Key)).Sum(item => BulkOf(item.Key) * item.Value);

    public bool StorageIsFull => StoredBulk > StorageLimit;

    public string StorageText => $"Bulk {StoredBulk} / {StorageLimit}";

    /// <summary>What the player reads when the storage stops them, or null.</summary>
    public string? WhyFull => StorageIsFull ? $"Storage is full · {StorageText}" : null;

    /// <summary>In tenths.</summary>
    public int BulkOf(string item) => _trips.BulkOf(item);

    public StorageTab TabOf(string item) => _trips.TabOf(item);

    /// <summary>The tools of the farm are in the backpack and take no storage.</summary>
    public bool IsStored(string item) => Data.Tool(item) == null;

    /// <summary>Whether everything still fits once a chest is gone and its price is back.</summary>
    private bool FitsWithout(PlaceableData chest)
        => (StoredTenths + (chest.Cost ?? Nothing).Sum(part => BulkOf(part.Key) * part.Value)) / Tenths <= StorageLimit - chest.Storage;

    /// <summary>Whether the player can part with the item for nothing. What someone buys or what breaks down into something has a better way out.</summary>
    public bool CanDiscard(string item) => IsStored(item) && _trips.MayLeave(item) && !GearLoot.Is(item) && !Market.Buys.ContainsKey(item);

    public bool Discard(string item, int count)
    {
        if (count <= 0 || Count(item) < count || !CanDiscard(item)) return false;
        Add(item, -count);
        return true;
    }
}

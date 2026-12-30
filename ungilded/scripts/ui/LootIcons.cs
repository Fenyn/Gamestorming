using Godot;
using Ungilded.Freeplay;

namespace Ungilded.UI;

/// <summary>The picture of anything a pack or the storage holds.</summary>
public static class LootIcons
{
    private const string Group = "group:", Shield = "shield";

    /// <param name="goods">Pictures of the homestead's items.</param>
    /// <param name="gear">Pictures of equipment, with one for each weapon group and kind of armor.</param>
    public static Texture2D? For(string id, ItemIconCatalog goods, ItemIconCatalog gear)
    {
        if (GearLoot.Parse(id) is not { } piece) return goods.For(id);
        if (gear.Icons.TryGetValue(piece.Id, out var own)) return own;
        string? kind = piece.Item is not { } item ? null : item.IsShield ? Shield : item.IsArmor ? item.ArmorCategory : item.WeaponGroup;
        return kind == null ? gear.Fallback : gear.For(Group + kind.ToLowerInvariant());
    }
}

using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Freeplay;

/// <summary>A piece of common gear without magic.</summary>
/// <param name="Armor">Its blueprint is kept with the armor blueprints.</param>
public sealed record GearPiece(string Id, string Name, int Level, bool Armor);

/// <summary>The gear that trips find and the smithy copies.</summary>
public static class GearCatalog
{
    private static int _read;
    private static IReadOnlyList<GearPiece> _all = [];

    public static IReadOnlyList<GearPiece> All
    {
        get
        {
            int items = PF2e.Import.GameDataLoader.Equipment.Count;
            if (_read == items) return _all;
            _read = items;
            // The weapon list gives level 1 to a few level 0 weapons for Freeplay.
            return _all = FreeplayEquipment.Blueprints.Select(weapon => new GearPiece(weapon.Id, weapon.Name, 0, false))
                .Concat(FreeplayEquipment.ShieldItems.Select(shield => new GearPiece(FreeplayEquipment.Id(shield), shield.Name, shield.Level, false)))
                .Concat(FreeplayEquipment.ArmorBlueprints.Select(armor => new GearPiece(armor.Id, armor.Name, armor.Level, true)))
                .Where(piece => PF2e.Import.GameDataLoader.FindEquipment(piece.Id) != null).DistinctBy(piece => piece.Id).ToArray();
        }
    }

    public static GearPiece? Find(string id) => All.FirstOrDefault(piece => piece.Id == id);

    public static bool KnowsBlueprint(this FreeplayProgress progress, string id) => progress.Blueprints.Contains(id) || progress.ArmorBlueprints.Contains(id);

    public static void LearnBlueprint(this FreeplayProgress progress, string id) => (Find(id)?.Armor == true ? progress.ArmorBlueprints : progress.Blueprints).Add(id);
}

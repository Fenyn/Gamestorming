using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Equipment;
using PF2e.Import;
using Ungilded.Freeplay;

namespace Ungilded.Story;

/// <summary>The weapons, armor and shields one hero wears and carries. Freeplay's record holds everything but the
/// armor, which it takes from the hero's build.</summary>
public sealed class GearSave
{
    public FreeplayWeaponInventory Held { get; set; } = new();
    public string? WornArmor { get; set; }
    public List<string> CarriedArmor { get; set; } = new();

    public static GearSave Of(PF2eCharacter hero)
    {
        var armor = hero.Equipment.CarriedItems.OfType<ArmorInstance>().Select(a => a.ItemId).ToList();
        var held = FreeplayWeaponInventory.Capture(hero);
        held.OtherItems = held.OtherItems.Where(i => !armor.Contains(i.Id)).ToArray();
        return new() { Held = held, WornArmor = hero.Equipment.WornArmor?.ItemId, CarriedArmor = armor };
    }

    public void PutOn(PF2eCharacter hero)
    {
        if (WornArmor == null) hero.Equipment.RemoveArmor();
        else hero.Equipment.EquipArmor(Armor(WornArmor));
        Held.Restore(hero);
        foreach (string id in CarriedArmor) hero.Equipment.CarryItem(Armor(id));
    }

    private static ArmorInstance Armor(string id) =>
        new(GameDataLoader.FindEquipment(id)?.ToArmorDefinition() ?? throw new InvalidOperationException($"Unknown saved armor: {id}"));
}

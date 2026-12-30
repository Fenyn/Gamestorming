using PF2e.CharacterComponents;
using PF2e.Core;
using PF2e.Equipment;
using PF2e.Import;
using Ungilded.Data;

namespace Ungilded.Freeplay;

/// <summary>Puts what the rules say the player's own hero holds and wears into the hero's pictures.</summary>
public static class OwnHeroHands
{
    /// <summary>Does nothing for anyone but the player's own hero.</summary>
    public static void Show(ICharacter hero)
    {
        if (hero.Id == OwnHero.Id) Show(hero.Equipment);
    }

    public static void Show(EquipmentHolder gear)
    {
        var armor = gear.WornArmor?.ArmorDef;
        var item = GameDataLoader.FindEquipment(armor?.ItemId);
        OwnHeroArt.Armor(armor?.ItemId ?? "", item?.BaseItem ?? item?.Name ?? "", armor?.Category.ToString() ?? "");
        var main = gear.MainHandWeapon is { Light: null } weapon ? weapon.WeaponDef : null;
        var off = gear.OffHandWeapon is { Light: null } second ? second.WeaponDef : null;
        OwnHeroArt.Hold(main?.BaseWeaponId ?? "", main?.Group.ToString() ?? "", gear.IsShieldInHand ? OwnHeroArms.Shield : off?.BaseWeaponId ?? "",
            gear.IsShieldInHand || gear.OffHandWeapon != null, gear.MainHandWeapon?.IsLoaded ?? true);
    }
}

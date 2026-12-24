using System;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Utilities;

namespace Ungilded.Freeplay;

/// <summary>
/// Light items in freeplay: the off-hand light choices, the shop's lights and oil, the default torch
/// for a hero with a free hand, and the hero card's light label. The rules are Core
/// <see cref="CarriedLights"/>; lights are lit at the start of each fight and burn only there.
/// </summary>
public static class FreeplayLights
{
    /// <summary>Lights a loadout can put in the off hand from the start.</summary>
    public static readonly string[] LoadoutIds = { LightItems.TorchId, LightItems.HoodedLanternId, LightItems.BullseyeLanternId };

    /// <summary>Lights the merchant sells.</summary>
    public static readonly string[] ShopIds =
        { LightItems.TorchId, LightItems.HoodedLanternId, LightItems.BullseyeLanternId, LightItems.GlowRodId, LightItems.EverlightCrystalId };

    public const int OilCost = 1;

    public static bool IsLight(string? id) => id != null && LightItems.IsLight(id);

    public static string Name(string id) => LightItems.Find(id)?.Name ?? id;

    /// <summary>Run gold for a light: its pack Price in gold pieces, at least 1.</summary>
    public static int GoldCost(string id) => Math.Max(1, (int)Math.Ceiling((LightItems.Find(id)?.PriceCopper ?? 100) / 100.0));

    /// <summary>A Rogue starts with a shortsword and a shield bearer with the shield; anyone else holds a torch.</summary>
    public static string DefaultOffHand(FreeplayHero hero)
        => hero.Class == "Rogue" ? "shortsword" : hero.Shield != null ? "shield" : LightItems.TorchId;

    /// <summary>Put a new light item in the off hand. The off-hand weapon and the shield go to the pack.</summary>
    public static bool Equip(ICharacter hero, string id)
    {
        if (!IsLight(id) || hero.Equipment == null || hero.Equipment.MainHandWeapon?.Hands == HandRequirement.TwoHands) return false;
        foreach (var held in CarriedLights.HeldLights(hero).ToArray())
        {
            var slot = hero.Appendages.FindSlotWithItem(held);
            if (slot == hero.Appendages.MainHand) continue;
            hero.Appendages.FreeSlot(slot.Index);
            hero.Equipment.CarryItem(held);
        }
        hero.Equipment.StowOffHand();
        if (hero.Equipment.IsShieldInHand) hero.Equipment.StowShield(hero);
        return CarriedLights.PlaceInHand(hero, LightItems.Create(id));
    }

    /// <summary>Core lights a held light only for a holder who can't see in the dark. A hero with darkvision still
    /// carries it for the others.</summary>
    public static void LightHeld(ICharacter hero)
    {
        foreach (var held in CarriedLights.HeldLights(hero).ToArray())
            if (!held.Light.Lit && !held.Light.Spent) held.Light.SetLit(true);
    }

    /// <summary>A pint of oil refills every lantern the hero owns. False when the hero has no lantern.</summary>
    public static bool Refuel(ICharacter hero)
    {
        var lanterns = CarriedLights.HeldLights(hero).Concat(CarriedLights.Stowed(hero)).Where(i => i.Light.Profile.BurnsOil).ToArray();
        foreach (var lantern in lanterns) lantern.Light.Refuel();
        return lanterns.Length > 0;
    }

    public static bool HasLantern(ICharacter hero)
        => CarriedLights.HeldLights(hero).Concat(CarriedLights.Stowed(hero)).Any(i => i.Light.Profile.BurnsOil);

    /// <summary>The hero card label: the held light and its time left, or an empty string.</summary>
    public static string Label(ICharacter hero)
    {
        var item = CarriedLights.HeldLights(hero).FirstOrDefault();
        if (item == null) return "";
        var light = item.Light;
        if (light.Profile.BurnSeconds <= 0) return light.Profile.Name;
        if (light.Spent) return $"{light.Profile.Name}  0 min";
        int minutes = (int)Math.Ceiling(light.RemainingSeconds / 60.0);
        return minutes >= 120 ? $"{light.Profile.Name}  {minutes / 60} h" : $"{light.Profile.Name}  {minutes} min";
    }

    /// <summary>Hover for the label: the light's radii.</summary>
    public static string Tooltip(ICharacter hero)
    {
        var item = CarriedLights.HeldLights(hero).FirstOrDefault();
        if (item == null) return "";
        var p = item.Light.Profile;
        string shape = p.ConeDegrees > 0 ? $"a {p.BrightFeet}-foot cone" : $"{p.BrightFeet} feet";
        return $"Bright light {shape}, dim light {p.DimFeet - p.BrightFeet} feet more. It is lit at the start of each fight and burns only in fights.";
    }
}

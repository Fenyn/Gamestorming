using System.Linq;
using PF2e.Data;

namespace Ungilded.Freeplay;

public sealed partial class FreeplaySession
{
    /// <summary>Buy a light and hold it in the off hand for this expedition.</summary>
    public bool BuyLight(string heroId, string lightId)
    {
        var hero = Heroes.FirstOrDefault(h => h.Id == heroId);
        int cost = FreeplayLights.GoldCost(lightId);
        if (!AtShop || hero == null || !FreeplayLights.ShopIds.Contains(lightId) || Run.Gold < cost
            || hero.Equipment.MainHandWeapon?.Hands == HandRequirement.TwoHands) return false;
        FreeOffHand(heroId);
        hero = Heroes.First(h => h.Id == heroId);
        if (!FreeplayLights.Equip(hero, lightId)) return false;
        Run.Gold -= cost;
        Run.Party.First(b => b.HeroId == heroId).OffHand = lightId;
        Capture(); return true;
    }

    /// <summary>Buy a pint of oil: every lantern the hero carries burns for 6 hours again.</summary>
    public bool BuyOil(string heroId)
    {
        var hero = Heroes.FirstOrDefault(h => h.Id == heroId);
        if (!AtShop || hero == null || Run.Gold < FreeplayLights.OilCost || !FreeplayLights.Refuel(hero)) return false;
        Run.Gold -= FreeplayLights.OilCost;
        Capture(); return true;
    }
}

using System;
using System.Linq;
using PF2e.Equipment;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
namespace Ungilded.Freeplay;
public sealed partial class FreeplaySession
{
    private void AdvanceEquipmentTime(TimeSpan elapsed)
    {
        FreeplayPlayingCards.Advance(Heroes, elapsed); ItemRules.AdvanceTime(Heroes, elapsed);
        foreach (var hero in Heroes)
        { WatchYourBackRules.AdvanceTime(hero, elapsed); hero.Combat.Rage.AdvanceTime(elapsed); TemporaryImmunityRules.AdvanceTimers(hero, elapsed); }
        // Exploration has no reaction prompt owner. Saves and damage resolve synchronously here.
        foreach (var hero in Heroes) PoisonAfflictionRules.AdvanceAsync(Exploration, hero, elapsed).GetAwaiter().GetResult();
        AdvanceExplorationTime(elapsed);
        if (Heroes.All(hero => hero.Health.IsDead)) Run.Defeated = true;
    }
    public bool PrepareDisguise(string heroId)
    {
        var hero = Heroes.FirstOrDefault(hero => hero.Id == heroId);
        if (hero == null || Run.Defeated || Run.Drafts.Count > 0 || Run.Current != null && !Run.CurrentResolved
            || !RogueFeatCatalog.Has(hero, "scoundrels-surprise") || !DisguiseRules.Prepare(hero, "Traveler", TimeSpan.FromMinutes(10))) return false;
        Run.PreparationMinutes += 10; Run.Hours += Run.PreparationMinutes / 60; Run.PreparationMinutes %= 60;
        AdvanceEquipmentTime(TimeSpan.FromMinutes(10)); Capture(); return true;
    }
    public bool BuyPoison(string heroId, string poisonId)
    {
        if (!AtShop || !PoisonCatalog.Ids.Contains(poisonId)) return false;
        var hero = Heroes.FirstOrDefault(hero => hero.Id == heroId); var poison = PoisonCatalog.Create(poisonId);
        int cost = PoisonCatalog.GoldCost(poisonId);
        if (hero == null || Run.Level < poison.Level || Run.Gold < cost) return false;
        Run.Gold -= cost; CarriedItemRules.Add(hero, new PoisonDose(poison)); Capture(); return true;
    }
    public bool BuyDisguiseKit(string heroId)
    {
        var hero = Heroes.FirstOrDefault(hero => hero.Id == heroId);
        if (!AtShop || hero == null || Run.Gold < 2 || DisguiseRules.HasKit(hero)) return false;
        Run.Gold -= 2; CarriedItemRules.Add(hero, new ItemInstance(new MiscItemDefinition
        { ItemId = "disguise-kit", ItemName = "Disguise kit", Bulk = 0.1f })); Capture(); return true;
    }
}

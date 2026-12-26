using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Data;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    private sealed record ShopChoice(string Id, string Name, int Cost, string Item,
        IReadOnlyList<string> Missing, Func<bool> Buy, string Tooltip = "", bool Equipped = false);

    private void ShowShop(string? heroId = null, string? selectedId = null)
    {
        foreach (var column in new[] { _left, _middle, _right }) ClearCampRows(column);
        ResetRunBrowseScrolls();
        CampHeading(_left, "Merchant");
        var people = new ButtonGroup();
        _assembly.AddChoice(_left, "Supplies", "", "", heroId == null, people, () => Guard(() => ShowShop()));
        foreach (var hero in Session.Heroes)
            _assembly.AddChoice(_left, hero.Name, FreeplayRoster.Find(hero.Id).Class, "", hero.Id == heroId,
                people, () => Guard(() => ShowShop(hero.Id)));
        var choices = new List<ShopChoice>();
        if (heroId == null)
            choices.Add(new("potion", "Healing potion", PotionCost, "", [], Session.BuyPotion, "Restore 1d8 HP outside combat."));
        else
        {
            var hero = Session.Heroes.First(h => h.Id == heroId);
            if (Session.OffersSalve(hero.Id))
                choices.Add(new(PF2e.Utilities.AntiparalysisSalve.ItemId, PF2e.Utilities.AntiparalysisSalve.Name, PF2e.Utilities.AntiparalysisSalve.PriceGp, "", [],
                    () => Session.BuySalve(hero.Id), PF2e.Utilities.AntiparalysisSalve.Effect));
            choices.Add(new("disguise-kit", "Disguise kit", 2, "", PF2e.Utilities.DisguiseRules.HasKit(hero) ? ["Already carried"] : [],
                () => Session.BuyDisguiseKit(hero.Id), "Tools for preparing a disguise."));
            foreach (string id in PF2e.Equipment.PoisonCatalog.Ids)
            {
                var poison = PF2e.Equipment.PoisonCatalog.Create(id);
                if (Session.Run.Level >= poison.Level) choices.Add(new(id, poison.ItemName, PF2e.Equipment.PoisonCatalog.GoldCost(id), "", [],
                    () => Session.BuyPoison(hero.Id, id), $"{poison.Exposure} poison. Fortitude DC {poison.SaveDC}."));
            }
            choices.Add(new("playing-cards", "Playing cards", PlayingCardCost, "", [], () => Session.BuyPlayingCards(hero.Id), "A deck of 52 cards."));
            if (PF2e.RuleEvents.Features.RogueFeatCatalog.Has(hero, "fanes-fourberie"))
            {
                var deck = PF2e.Utilities.PlayingCardRules.Decks(hero).FirstOrDefault(deck =>
                    deck.Enchantment.PotencyBonus == 0 || deck.Enchantment.Striking == StrikingRuneLevel.None);
                int deckRuneLevel = deck?.Enchantment.PotencyBonus > 0 ? 4 : 2;
                if (Session.Run.Level >= deckRuneLevel)
                    choices.Add(new("deck-rune", "Playing-card deck rune", RuneCost, "",
                        deck == null ? ["Playing-card deck"] : [], () => Session.BuyDeckRune(hero.Id),
                        "Etch a potency or striking rune on a carried deck. Its cards share the rune."));
            }
            foreach (var (mount, animal) in FreeplayMounts.For(Ungilded.Autoload.DataManager.Instance, hero))
                choices.Add(new(mount.Kind, animal.CreatureName, mount.Gold, "", [], () => Session.BuyMount(hero.Id, mount.Kind),
                    $"{animal.StatBlock.MaxHP} HP, Speed {animal.StatBlock.SpeedInFeet} feet. {hero.Name} starts each fight on its back. It takes one action for each Command an Animal."
                        + (mount.Trained ? "" : " It panics when a fight begins or it is attacked, and runs until its rider commands it."),
                    Session.Run.Mounts.GetValueOrDefault(hero.Id)?.Kind == mount.Kind));
            var weapon = hero.Equipment.MainHandWeapon;
            choices.Add(new("off-hand", "Off-hand dagger", WeaponCost, "dagger",
                weapon?.Hands == HandRequirement.TwoHands ? ["One free hand"] : [], () => Session.BuyOffHand(hero.Id),
                "Equip a dagger in the off hand. Stows the shield."));
            string heldLight = Session.Run.Party.First(b => b.HeroId == heroId).OffHand ?? "";
            foreach (string lightId in FreeplayLights.ShopIds)
                if (Session.Run.Level >= (PF2e.Equipment.LightItems.Find(lightId)?.Level ?? 0))
                    choices.Add(new(lightId, FreeplayLights.Name(lightId), FreeplayLights.GoldCost(lightId), "",
                        weapon?.Hands == HandRequirement.TwoHands ? ["One free hand"] : [], () => Session.BuyLight(hero.Id, lightId),
                        PF2e.Equipment.LightItems.Find(lightId)!.Description + " Held in the off hand; stows the off-hand weapon or shield.",
                        heldLight == lightId));
            choices.Add(new(PF2e.Equipment.LightItems.OilId, "Oil (1 pint)", FreeplayLights.OilCost, "",
                FreeplayLights.HasLantern(hero) ? [] : ["Lantern"], () => Session.BuyOil(hero.Id),
                "Refill every lantern this hero carries. A pint lasts 6 hours."));
            bool potency = weapon?.PotencyBonus == 0;
            var missing = new List<string>();
            if (weapon == null) missing.Add("Equipped weapon");
            int runeLevel = potency ? 2 : 4;
            if (!potency && weapon?.Striking != StrikingRuneLevel.None) missing.Add("Weapon without a striking rune");
            if (Session.Run.Level >= runeLevel)
                choices.Add(new("rune", potency ? "+1 potency" : "Striking", RuneCost, "", missing,
                    () => Session.BuyRune(hero.Id), "Upgrade the current weapon for this expedition."));
            var unarmed = hero.Equipment.UnarmedAttack;
            bool unarmedPotency = (unarmed?.PotencyBonus ?? 0) == 0;
            if (Session.Run.Level >= (unarmedPotency ? 2 : 4) && (unarmed?.Striking ?? PF2e.Data.StrikingRuneLevel.None) == PF2e.Data.StrikingRuneLevel.None)
                choices.Add(new("unarmed-rune", unarmedPotency ? "Unarmed +1 potency" : "Unarmed striking", RuneCost, "", [],
                    () => Session.BuyRune(hero.Id, unarmed: true), "Apply a rune to your unarmed attacks for this expedition, including Animal instinct attacks."));
            foreach (var blueprint in FreeplayEquipment.Blueprints.Where(b => b.Level <= Session.Run.Level).OrderBy(b => b.Name))
                choices.Add(new(blueprint.Id, FreeplayEquipment.IsShieldAttachment(blueprint.Weapon) ? FreeplayEquipment.ShieldSelectionName(blueprint.Weapon) : blueprint.Name, WeaponCost, blueprint.Weapon,
                    !FreeplayEquipment.Proficient(hero, blueprint.Weapon) ? [$"Trained with {blueprint.Name}"]
                        : FreeplayEquipment.IsShieldAttachment(blueprint.Weapon) && hero.Equipment.MainHandWeapon?.Hands == HandRequirement.TwoHands ? ["One free hand"] : [],
                    () => Session.BuyWeapon(hero.Id, blueprint.Id), "Equip for this expedition. Does not unlock a starting blueprint.",
                    (FreeplayEquipment.IsShieldAttachment(blueprint.Weapon) ? Session.Run.Party.First(b => b.HeroId == heroId).OffHand
                        : Session.Run.Party.First(b => b.HeroId == heroId).Weapon) == blueprint.Weapon));
        }
        CampContext(_middle, heroId == null ? "Supplies" : "Equipment");
        bool Available(ShopChoice choice) => choice.Equipped || choice.Missing.Count == 0 && Session.Run.Gold >= choice.Cost;
        var selected = choices.FirstOrDefault(c => c.Id == selectedId)
            ?? choices.FirstOrDefault(Available) ?? choices.FirstOrDefault();
        var group = new ButtonGroup();
        CampBrowseSections(_middle, choices, Available, choice =>
        {
            string state = choice.Equipped ? "Equipped" : choice.Missing.Count > 0 ? "Requires"
                : Session.Run.Gold < choice.Cost ? "Shortfall" : "Available";
            _assembly.AddChoice(_middle, choice.Name, $"{choice.Cost} gold", state, choice == selected, group,
                () => Guard(() => Preview(choice)), choice.Tooltip, choice.Equipped);
        });
        if (selected != null) Preview(selected);
        void Preview(ShopChoice choice)
        {
            ClearCampRows(_right);
            GetNode<ScrollContainer>("%Right").ScrollVertical = 0;
            CampHeading(_right, choice.Name);
            CampContext(_right, "This expedition").TooltipText = "Merchant purchases do not unlock starting equipment or spend unlock points.";
            CampFields(_right, new("Cost", $"{choice.Cost} gold"));
            CampFields(_right, new("Gold", Session.Run.Gold.ToString()));
            int shortfall = Math.Max(0, choice.Cost - Session.Run.Gold);
            if (shortfall > 0 && !choice.Equipped) CampFields(_right, new("Shortfall", $"{shortfall} gold"));
            CampRequirements(_right, choice.Missing);
            Button(_right, choice.Equipped ? "Equipped" : $"Buy / {choice.Cost} gold", () =>
            {
                if (choice.Equipped || choice.Missing.Count > 0 || Session.Run.Gold < choice.Cost || !choice.Buy()) return;
                Save(); ShowRun(); ShowShop(heroId, choice.Id);
            }, choice.Tooltip, choice.Equipped || shortfall > 0 || choice.Missing.Count > 0);
            if (choice.Id == "potion")
            {
                CampFields(_right, new("Healing", "1d8 HP"));
                CampFields(_right, new("Carried", Session.Run.Potions.ToString()));
            }
            else if (choice.Id == "rune" && heroId != null)
            {
                var build = Session.Run.Party.First(b => b.HeroId == heroId);
                CampFields(_right, new("Weapon", Presets.RosterFeats.Name(build.Weapon)));
            }
            else CampEquipmentDetails(_right, choice.Item);
        }
    }

    private void ResetRunBrowseScrolls()
    {
        GetNode<ScrollContainer>("%Left").ScrollVertical = 0;
        GetNode<ScrollContainer>("%Middle").ScrollVertical = 0;
        GetNode<ScrollContainer>("%Right").ScrollVertical = 0;
    }
}

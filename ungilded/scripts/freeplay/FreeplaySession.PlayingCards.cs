using System.Linq;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;

namespace Ungilded.Freeplay;

public sealed partial class FreeplaySession
{
    public bool BuyPlayingCards(string heroId)
    {
        var hero = Heroes.FirstOrDefault(hero => hero.Id == heroId);
        if (!AtShop || hero == null || Run.Gold < Rules.PlayingCardCost) return false;
        CarriedItemRules.Add(hero, new PlayingCardDeck()); Run.Gold -= Rules.PlayingCardCost; Capture(); return true;
    }
    public bool BuyDeckRune(string heroId)
    {
        var hero = Heroes.FirstOrDefault(hero => hero.Id == heroId);
        var deck = hero == null ? null : PlayingCardRules.Decks(hero).FirstOrDefault(deck => deck.Enchantment.PotencyBonus == 0
            || deck.Enchantment.Striking == StrikingRuneLevel.None);
        if (!AtShop || hero == null || deck == null || !RogueFeatCatalog.Has(hero, PlayingCardRules.StanceId) || Run.Gold < Rules.RuneCost) return false;
        if (deck.Enchantment.PotencyBonus == 0 && Run.Level >= 2) deck.Enchantment.PotencyBonus = 1;
        else if (deck.Enchantment.Striking == StrikingRuneLevel.None && Run.Level >= 4) deck.Enchantment.Striking = StrikingRuneLevel.Striking;
        else return false;
        foreach (var card in deck.Cards) card.SyncRunes(); Run.Gold -= Rules.RuneCost; Capture(); return true;
    }
}

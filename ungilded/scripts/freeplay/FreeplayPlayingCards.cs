using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Utilities;

namespace Ungilded.Freeplay;

public sealed record FreeplayCard(Guid Id, PlayingCardWeaponKind Kind, bool Missing, double MissingSeconds, bool Owned, string Hand, ItemStateSnapshot? State = null);
public sealed record FreeplayDeck(Guid Id, int Total, int Available, int Destroyed, int Potency, int Striking, string[] Runes, bool Owned, string Hand, FreeplayCard[] Cards);

public static class FreeplayPlayingCards
{
    private static string Hand(PF2eCharacter actor, ItemInstance item) => actor.Appendages.MainHand?.HeldItem == item ? "main"
        : actor.Appendages.OffHand?.HeldItem == item ? "off" : "";
    public static FreeplayDeck[] Capture(PF2eCharacter actor)
    {
        var owned = PlayingCardRules.Owned(actor);
        return owned.OfType<PlayingCardDeck>().Concat(owned.OfType<PlayingCardWeapon>().Select(card => card.Deck)).Distinct()
            .Select(deck => new FreeplayDeck(deck.DeckId, deck.TotalCards, deck.AvailableCards, deck.DestroyedCards, deck.Enchantment.PotencyBonus,
                (int)deck.Enchantment.Striking, deck.Enchantment.PropertyRunes.Select(rune => rune.ItemId).ToArray(), owned.Contains(deck), Hand(actor, deck),
                deck.Cards.Select(card => new FreeplayCard(card.CardId, card.Kind, card.Missing, card.MissingSeconds, owned.Contains(card), Hand(actor, card), card.CaptureState())).ToArray())).ToArray();
    }
    public static void Restore(PF2eCharacter actor, FreeplayDeck[] snapshots, Dictionary<Guid, PlayingCardDeck>? shared = null)
        => Restore(actor, snapshots, shared, null);
    public static void Restore(PF2eCharacter actor, FreeplayDeck[] snapshots, Dictionary<Guid, PlayingCardDeck>? shared, Dictionary<Guid, PoisonBatch>? batches)
    {
        shared ??= new();
        foreach (var snapshot in snapshots)
        {
            if (!shared.TryGetValue(snapshot.Id, out var deck))
            {
                shared[snapshot.Id] = deck = new PlayingCardDeck(snapshot.Total, snapshot.Id);
                foreach (var card in snapshot.Cards) deck.RestoreCard(card.Id, card.Kind, card.Missing, card.MissingSeconds).RestoreState(card.State, batches);
                deck.RestoreCounts(snapshot.Available, snapshot.Destroyed);
                deck.Enchantment.PotencyBonus = snapshot.Potency; deck.Enchantment.Striking = (StrikingRuneLevel)snapshot.Striking;
                foreach (string id in snapshot.Runes) deck.Enchantment.PropertyRunes.Add(PropertyRuneRegistry.CreateDefinition(id)
                    ?? throw new InvalidOperationException($"Unknown deck rune: {id}"));
            }
            if (snapshot.Owned) Place(deck, snapshot.Hand);
            foreach (var card in snapshot.Cards.Where(card => card.Owned))
                Place(deck.Cards.Single(item => item.CardId == card.Id), card.Hand);
        }
        void Place(ItemInstance item, string hand)
        {
            bool success = hand switch { "main" => actor.Appendages.SetMainHand(item), "off" => actor.Appendages.SetOffHand(item), _ => true };
            if (!success) throw new InvalidOperationException($"Could not restore {item.ItemName} in {hand} hand.");
            if (hand == "") CarriedItemRules.Add(actor, item);
        }
    }
    public static void Advance(IEnumerable<PF2eCharacter> heroes, TimeSpan elapsed)
    {
        var party = heroes.ToArray();
        foreach (var deck in party.SelectMany(hero => PlayingCardRules.Owned(hero)).Select(item => item is PlayingCardDeck deck ? deck
            : item is PlayingCardWeapon card ? card.Deck : null).OfType<PlayingCardDeck>().Distinct())
        {
            var holder = party.OrderByDescending(deck.CountInPossession).First(); deck.AdvanceTime(holder, elapsed);
        }
    }
}

using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckRogueBatch()
    {
        foreach (var definition in RogueFeatCatalog.Definitions.Where(row => row.Level == 4))
        {
            var option = FreeplayOptions.Find(definition.Id);
            Check($"{definition.Id}: Core implementation and source level", option.Level == 4
                && option.Factory().GetType().Assembly == typeof(BaseAction).Assembly);
            Check($"{definition.Id}: every granted action has host metadata", option.Factory().GrantedActions
                .All(action => SkillActionCatalog.IdForGrantedAction(action) != null));
        }
        using (var arena = new Arena())
        {
            var actor = arena.Actor;
            actor.Features.GrantFeature(new FanesFourberieFeature());
            actor.Equipment.StowMainHand(); actor.Equipment.StowOffHand(); actor.Equipment.StowShield(actor);
            CarriedItemRules.Add(actor, new PlayingCardDeck());
            Check("Fane's Fourberie is a self-targeted stance command", SkillActionCatalog.Get("fanes-fourberie")?.Mode == SkillExecutionMode.Self);
            Check("Fane's Fourberie executes through the host", await arena.Executor.ExecuteSelfSkill(actor, "fanes-fourberie") == ActionExecutionResult.Completed);
            Check("Draw Playing Card executes through the host", await arena.Executor.ExecuteSelfSkill(actor, "draw-playing-card") == ActionExecutionResult.Completed);
            Check("The host draws one physical card with two total action payments", actor.Actions.TotalActionsRemaining == 1
                && actor.Equipment.MainHandWeapon is PlayingCardWeapon && PlayingCardRules.Decks(actor).Single().AvailableCards == 51);
        }
        using (var arena = new Arena())
        {
            arena.Actor.Features.GrantFeature(RogueFeatCatalog.Create("head-stomp"));
            arena.Grid.PlaceCreature(arena.Target, new(2, 1));
            arena.Target.Conditions.AddCondition(ConditionDatabase.Instance.Prone);
            arena.Runtime.Random.EnqueueD20(20);
            Check("Head Stomp executes through the host", await arena.Executor.ExecuteSkillAction(arena.Actor, "head-stomp", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            Check("Head Stomp presents its native attack once", arena.Events.Count(evt => evt.Type == BattleEventType.AttackRolled) == 1);
            Check("Head Stomp applies stupefied through Core", arena.Target.Conditions.HasCondition(Condition.Stupefied));
        }
        using (var arena = new Arena())
        {
            arena.Actor.Features.GrantFeature(RogueFeatCatalog.Create("battle-assessment")); arena.Target.Combat.IsOnGuard = true;
            arena.Runtime.Random.EnqueueD20(1);
            Check("Battle Assessment executes through the host", await arena.Executor.ExecuteSkillAction(arena.Actor, "battle-assessment", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            var report = arena.Events.Single(evt => evt.Type == BattleEventType.ActionUsed);
            Check("Secret assessment presents information without disclosing the check result", report.Description.Contains("assesses")
                && report.Degree == null && !report.Description.Contains("CriticalFailure") && !report.Description.Contains("false", StringComparison.OrdinalIgnoreCase));
            Check("Battle Assessment immunity blocks a second attempt", await arena.Executor.ExecuteSkillAction(arena.Actor, "battle-assessment", arena.Target.GridPosition) == ActionExecutionResult.Rejected
                && arena.Actor.Actions.TotalActionsRemaining == 2);
        }
        CheckPlayingCardPersistence();
    }

    private void CheckPlayingCardPersistence()
    {
        var first = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "elara" }, 4);
        var second = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "player" }, 4);
        first.Equipment.StowMainHand(); second.Equipment.StowMainHand();
        var deck = new PlayingCardDeck(); CarriedItemRules.Add(first, deck);
        deck.Enchantment.PotencyBonus = 1; deck.Enchantment.Striking = StrikingRuneLevel.Striking;
        var firstCard = deck.Draw(PlayingCardWeaponKind.Dagger); first.Equipment.DrawMainHand(firstCard);
        var secondCard = deck.Draw(PlayingCardWeaponKind.Dart); second.Equipment.DrawMainHand(secondCard);
        var lost = deck.RestoreCard(Guid.NewGuid(), PlayingCardWeaponKind.Dagger, true, 30); deck.RestoreCounts(49, 0);
        var savedFirst = JsonSerializer.Deserialize<FreeplayWeaponInventory>(JsonSerializer.Serialize(FreeplayWeaponInventory.Capture(first)))!;
        var savedSecond = JsonSerializer.Deserialize<FreeplayWeaponInventory>(JsonSerializer.Serialize(FreeplayWeaponInventory.Capture(second)))!;
        var restoredFirst = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "elara" }, 4);
        var restoredSecond = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "player" }, 4);
        var shared = new Dictionary<Guid, PlayingCardDeck>(); savedFirst.Restore(restoredFirst, shared); savedSecond.Restore(restoredSecond, shared);
        var restoredDeck = PlayingCardRules.Decks(restoredFirst).Single();
        var held = (PlayingCardWeapon)restoredSecond.Equipment.MainHandWeapon;
        Check("Deck and card IDs survive inventory JSON", restoredDeck.DeckId == deck.DeckId && held.CardId == secondCard.CardId);
        Check("Cards held by different heroes retain one shared deck", ReferenceEquals(held.Deck, restoredDeck)
            && ReferenceEquals(((PlayingCardWeapon)restoredFirst.Equipment.MainHandWeapon).Deck, restoredDeck));
        Check("Finite cards and lost-card timers survive save and restore", restoredDeck.AvailableCards == 49
            && restoredDeck.Cards.Single(card => card.CardId == lost.CardId).MissingSeconds == 30);
        Check("Deck runes survive save and restore", restoredDeck.Enchantment.PotencyBonus == 1 && restoredDeck.Enchantment.Striking == StrikingRuneLevel.Striking);
        FreeplayPlayingCards.Advance(new[] { restoredFirst, restoredSecond }, TimeSpan.FromSeconds(30));
        Check("Party time advances a shared deck once and recovers its missing card", restoredDeck.AvailableCards == 50 && restoredDeck.Cards.Count == 2);
    }
}

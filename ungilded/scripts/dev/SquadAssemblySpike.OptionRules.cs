using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private void CheckOptionEligibilityParity()
    {
        int comparisons = 0;
        int offers = 0, offerFailures = 0;
        var failures = new List<string>();
        var all = FreeplayOptions.All.Select(option => option.Id).ToHashSet();
        IReadOnlySet<string>?[] unlockSets = [null, new HashSet<string>(), FreeplayOptions.StarterUnlocks, all];
        foreach (var entry in FreeplayRoster.All)
        foreach (int level in new[] { 1, 2, 3, 4, 6, 10 })
        {
            var plain = new FreeplayBuild { HeroId = entry.Id, Weapon = entry.Weapon };
            var filled = plain.Copy();
            foreach (var slot in FreeplayOptions.Slots(entry.Id, level))
            {
                var before = PresetCharacters.BuildFreeplay(filled, slot.Level);
                var option = OptionEligibilityBaseline.Eligible(filled, slot, before).FirstOrDefault();
                if (option != null) filled.Picks.Add(new(slot.Level, slot.Kind, option.Id));
            }
            foreach (var build in new[] { plain, filled })
            {
                var hero = PresetCharacters.BuildFreeplay(build, level);
                foreach (var slot in FreeplayOptions.Slots(entry.Id, level))
                foreach (var unlocked in unlockSets)
                {
                    var expected = OptionEligibilityBaseline.Eligible(build, slot, hero, unlocked).Select(option => option.Id);
                    var actual = FreeplayOptions.Eligible(build, slot, hero, unlocked).Select(option => option.Id);
                    comparisons++;
                    if (!expected.SequenceEqual(actual)) failures.Add($"{entry.Id} L{level} {slot.Key} unlocks={unlocked?.Count.ToString() ?? "run"}");
                }
                var offerSlot = FreeplayOptions.Slots(entry.Id, level).LastOrDefault();
                if (offerSlot != null)
                {
                    var expectedOffer = OptionEligibilityBaseline.Eligible(build, offerSlot, hero);
                    var random = new Random(4817);
                    for (int i = expectedOffer.Count - 1; i > 0; i--)
                    { int j = random.Next(i + 1); (expectedOffer[i], expectedOffer[j]) = (expectedOffer[j], expectedOffer[i]); }
                    offers++;
                    if (!expectedOffer.Take(3).Select(option => option.Id).SequenceEqual(FreeplayOptions.Offer(build, offerSlot, hero, 4817))) offerFailures++;
                }
            }
        }
        Check($"eligibility matches frozen pre-refactor logic across {comparisons} camp/run cases ({string.Join("; ", failures.Take(8))})", failures.Count == 0);
        Check($"run offers preserve candidates and seed across {offers} builds", offerFailures == 0);
    }

    private void CheckOptionStateModel(FreeplayRules rules)
    {
        var progress = new FreeplayProgress { Points = 0 };
        string lockedHero = FreeplayRoster.All.First(hero => !progress.Heroes.Contains(hero.Id)).Id;
        var preview = progress.PreviewBuild(lockedHero);
        preview.Weapon = "dagger"; preview.Picks.Add(new(2, FreeplayOptions.Archetype, "medic-dedication"));
        Check("previewing a locked character creates no build and keeps the default independent", !progress.Builds.ContainsKey(lockedHero)
            && progress.PreviewBuild(lockedHero).Weapon == FreeplayRoster.Find(lockedHero).Weapon
            && progress.PreviewBuild(lockedHero).Picks.Count == 0);
        var existing = progress.BuildFor("player");
        existing.Picks.Add(new(1, FreeplayOptions.Class, "sudden-charge"));
        preview = progress.PreviewBuild("player");
        preview.Picks.Clear(); preview.Spells.Add(new(0, 0, "invalid")); preview.Armor = "";
        Check("previewing an existing character copies nested selections", existing.Picks.Count == 1 && existing.Spells.Count == 0 && existing.Armor == null);
        Check("unaffordable character and feat purchases spend no points or unlocks", !progress.BuyHero(lockedHero, rules.HeroCost)
            && !progress.BuyOption("diehard", rules.FeatCost) && progress.Points == 0
            && !progress.Heroes.Contains(lockedHero) && !progress.Unlocked.Contains("diehard"));
        progress.Points = 100;
        Check("boss feat cannot be bought with points", !progress.BuyOption("inspiring-marshal-stance", rules.FeatCost)
            && progress.Points == 100 && !progress.Unlocked.Contains("inspiring-marshal-stance"));
        Check("legal purchases charge once and repeated purchases are harmless", progress.BuyHero(lockedHero, rules.HeroCost)
            && progress.BuyOption("diehard", rules.FeatCost) && !progress.BuyHero(lockedHero, rules.HeroCost)
            && !progress.BuyOption("diehard", rules.FeatCost) && progress.Points == 100 - rules.HeroCost - rules.FeatCost);
        var marshal = FreeplayOptionRequirements.Describe(FreeplayOptions.Find("inspiring-marshal-stance"));
        var medic = FreeplayOptionRequirements.Describe(FreeplayOptions.Find("medic-dedication"));
        Check("Inspiring Marshal Stance exposes every build prerequisite", new[] { "Level 4", "Marshal Dedication", "Trained Diplomacy" }.All(marshal.Contains));
        Check("Medic Dedication exposes every build prerequisite", new[] { "Level 2", "Battle Medicine", "Trained Medicine" }.All(medic.Contains));
        progress.Points = 0; progress.Unlocked.Remove("diehard");
        var access = FreeplayAccess.Option(FreeplayOptions.Find("diehard"), progress, rules.FeatCost);
        Check("point acquisition exposes exact cost balance and deficit", !access.CanAcquire && access.Shortfall == rules.FeatCost
            && access.Cost == rules.FeatCost && access.Balance == 0);
        Check("every boss feat exposes its specific boss and blocks point acquisition", FreeplayOptions.All.Where(option => option.Boss != null)
            .All(option => FreeplayAccess.Option(option, progress, rules.FeatCost) is var gate && !gate.CanAcquire
                && gate.Method.Contains(FreeplayAccess.BossName(option.Boss!)) && gate.Cost == null));
        Check("undiscovered blueprint describes a random reward without a purchase", FreeplayAccess.Blueprint(false) is var blueprint
            && !blueprint.CanAcquire && blueprint.Cost == null && blueprint.Method.Contains("Random")
            && blueprint.Method.Contains("treasure") && blueprint.Method.Contains("boss"));
        progress = new FreeplayProgress();
        var session = new FreeplaySession(progress, rules); session.Start(2981);
        session.Run.Current = new(8702, FreeplayNodeKind.Merchant, 1, "forest", ""); session.Run.CurrentResolved = true;
        session.Run.Gold = 0;
        int potions = session.Run.Potions;
        var equipment = session.Run.Party.Select(build => (build.Weapon, build.OffHand)).ToArray();
        Check("shop rejects unaffordable purchases without equipment or gold mutation", !session.BuyPotion()
            && !session.BuyWeapon("player", "greatsword") && !session.BuyOffHand("player") && !session.BuyRune("player")
            && session.Run.Gold == 0 && session.Run.Potions == potions && equipment.SequenceEqual(session.Run.Party.Select(build => (build.Weapon, build.OffHand))));
        session.Run.Gold = 100;
        Check("shop rune level gate preserves gold", !session.BuyRune("player") && session.Run.Gold == 100);
        int blueprints = progress.Blueprints.Count;
        Check("legal shop purchase charges gold without a permanent blueprint", session.BuyWeapon("player", "greatsword")
            && session.Run.Gold == 100 - rules.WeaponCost && progress.Blueprints.Count == blueprints);
        int gold = session.Run.Gold;
        Check("two-handed weapon blocks off-hand purchase without charge", !session.BuyOffHand("player") && session.Run.Gold == gold);
        session.Run.Current = new(8703, FreeplayNodeKind.Retraining, 1, "forest", "");
        var build = session.Run.Party.First(b => b.HeroId == "player");
        var oldPick = build.Picks.Last(); var candidate = build.Copy(); candidate.Picks.RemoveAt(candidate.Picks.Count - 1);
        var candidateHero = PresetCharacters.BuildFreeplay(candidate, oldPick.Level);
        var replacement = OptionEligibilityBaseline.Eligible(candidate, new(oldPick.Level, oldPick.Slot), candidateHero)
            .First(option => option.Id != oldPick.Option && !progress.Unlocked.Contains(option.Id));
        Check("run retraining permits an eligible account-locked feat without unlocking it", session.Retrain("player", replacement.Id)
            && build.Picks.Last().Option == replacement.Id && !progress.Unlocked.Contains(replacement.Id)
            && session.Run.Current == null && !session.Retrain("player", oldPick.Option));
    }
}

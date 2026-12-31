using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Utilities;
using Ungilded.Autoload;

namespace Ungilded.Freeplay;

/// <summary>Trips of heroes who keep their own level. XP counts at once. The hero fights on at the level they set out with, because the
/// choices of a new level are made at home.</summary>
public sealed partial class FreeplaySession
{
    /// <summary>The rules of trips from home, or null in Freeplay.</summary>
    public TripRules? Trip { get; }

    private HomeRoster Home => Progress.Home ?? throw new InvalidOperationException("The save has no heroes at home.");

    /// <summary>The place of the trip under way, or null.</summary>
    public TripPlace? Place => Progress.Run?.Haul is { } haul ? Trip?.Place(haul.Place) : null;

    /// <summary>The places that are open in this save.</summary>
    public IReadOnlyList<TripPlace> Places => Trip!.Places.Where(place => place.IsOpen(Progress.Stories, Home.Firsts)).ToList();

    /// <returns>Potions the party can't carry without being encumbered. They stay at home.</returns>
    public int StartTrip(TripPlace place, int seed, int potions, TripMeal? meal = null)
    {
        StartDungeon(seed, place.Floors, new Random(seed).Next(place.Rooms[0], place.Rooms[1] + 1), place.Theme);
        Run.PlaceLevel = place.Level;
        Run.Haul = new() { Place = place.Id, PotionsBrought = potions, Meal = meal };
        Run.Potions = potions;
        foreach (var hero in Heroes) Home.Of(hero.Id).Kit.Give(hero);
        int left = PackPotions();
        Capture();
        return left;
    }

    /// <summary>What the meal gives as a fight starts.</summary>
    public void MealBeforeFight()
    {
        if (Run.Haul?.Meal is not { TempHp: > 0 } meal) return;
        foreach (var hero in Heroes.Where(hero => hero.Health.IsAlive)) hero.Health.GrantTempHP(meal.TempHp, meal);
    }

    /// <summary>What it gives once the fight is won. Its temporary Hit Points end with the fight.</summary>
    private void MealAfterFight()
    {
        if (Run.Haul?.Meal is not { } meal) return;
        foreach (var hero in Heroes.Where(hero => hero.Health.IsAlive))
        {
            hero.Health.ClearTempHP(meal);
            if (meal.Heal > 0) hero.Health.Heal(meal.Heal);
        }
    }

    /// <summary>End the trip. XP and worn gear stay; gold, potions, finds and the pack only come home with the party.</summary>
    public TripEnd EndTrip(bool returned)
    {
        var haul = Run.Haul ?? new();
        Progress.KeepWornGear(Run);
        foreach (var build in Run.Party)
        {
            var kept = Progress.BuildFor(build.HeroId);
            if (returned && build.WizardBook != null) kept.WizardBook = build.WizardBook.Copy();
            var standing = Home.Of(build.HeroId);
            if (Heroes.FirstOrDefault(hero => hero.Id == build.HeroId) is { } hero) standing.Kit = HeroKit.Take(hero, standing.Kit, returned);
        }
        if (returned) Progress.KeepFinds(haul, Trip!.Join);
        var end = new TripEnd(returned, Run.Party.Select(build => build.HeroId).ToArray(),
            Heroes.Where(hero => hero.Health.IsDead).Select(hero => hero.Id).ToArray(), returned ? Run.Gold : 0,
            returned ? Run.Potions : Math.Min(Run.Potions, haul.PotionsBrought),
            returned ? haul.All(Trip!.Potion) : new Dictionary<string, int>());
        Progress.Run = null;
        Heroes.Clear();
        SeatParty();
        Notice = "";
        return end;
    }

    /// <summary>End a trip that <see cref="EndTrip"/> can't end. The packs of the heroes are as they were before it. The rest comes home
    /// by the same rules, and what got there already is not counted twice.</summary>
    public TripEnd SalvageTrip(FreeplayRun run, bool returned)
    {
        var haul = run.Haul ?? new();
        Progress.KeepWornGear(run);
        if (returned) Progress.KeepFinds(haul, Trip!.Join);
        Progress.Run = null;
        return new(returned, run.Party.Select(build => build.HeroId).Where(FreeplayRoster.Has).ToArray(),
            Heroes.Where(hero => hero.Health.IsDead).Select(hero => hero.Id).ToArray(), returned ? run.Gold : 0,
            returned ? run.Potions : Math.Min(run.Potions, haul.PotionsBrought), returned ? haul.All(Trip!.Potion) : new Dictionary<string, int>());
    }

    /// <summary>XP for the four who went, and a share of it for everyone at home.</summary>
    private void EarnXp(int xp)
    {
        foreach (string id in Progress.Heroes)
        {
            var standing = Home.Of(id);
            (standing.Level, standing.Experience) = XpAfter(id, xp);
        }
    }

    /// <summary>The level and XP a hero has once the party earns <paramref name="xp"/>.</summary>
    public (int Level, int Experience) XpAfter(string heroId, int xp)
    {
        var standing = Home.Of(heroId);
        int gain = Run.Party.Any(build => build.HeroId == heroId) ? xp : HomeXp(xp);
        return FreeplayCombatReward.ProjectLevel(standing.Level, standing.Experience, gain, Trip!.LevelXp, Rules.MaxLevel);
    }

    public int HomeXp(int xp) => (int)(xp * Trip!.HomeShare);

    public bool HasBeatenBoss(TripPlace place) => Home.Firsts.Contains(TripPlace.BossFirst(place.Id));

    private string First(string kind) => $"{kind}:{Place!.Id}";
    private string FloorFirst => $"{First("floor")}:{Run.Dungeon!.Floor + 1}";

    /// <summary>Put what a find holds with the haul and return its name. A critical success finds half as many again.</summary>
    private string BringItem(DungeonFindState find, bool critical)
    {
        int count = find.Count + (critical ? Math.Max(1, (int)(find.Count * DungeonFinds.CriticalShare)) : 0);
        Bring(find.Item!, count);
        string got = $"{Trip!.ItemName(find.Item!)} +{count}";
        if (find.Gold == 0) return got;
        Run.Gold += find.Gold;
        return $"{got} · {find.Gold} gold";
    }

    internal void Bring(string item, int count) => Run.Haul!.Items[item] = Run.Haul.Items.GetValueOrDefault(item) + count;

    private string OpenTunnel()
    {
        var tunnel = Place!.Tunnel!;
        Progress.Stories.Add(tunnel.Story);
        Home.Firsts.Add($"secret:{tunnel.Story}");
        return tunnel.Name;
    }

    /// <summary>The key a chest can hold, until one is home.</summary>
    private void FindKey(TripPlace place)
    {
        int before = Home.Chests.GetValueOrDefault(place.Id);
        Home.Chests[place.Id] = before + 1;
        if (place.Key is not { } key || Progress.Stories.Contains(key.Story)) return;
        if (new Random(FreeplayRun.Mix(Run.Seed, before, KeySalt)).NextDouble() >= key.Chances[Math.Min(before, key.Chances.Length - 1)]) return;
        Bring(key.Item, 1);
        Run.Haul!.Stories.Add(key.Story);
        Notice += $" · {Trip!.ItemName(key.Item)}";
    }

    private const int KeySalt = 6121;

    private void PayFight(FreeplayCombatReward reward, bool boss)
    {
        EarnXp(reward.PartyXp);
        if (boss) Home.Firsts.Add(TripPlace.BossFirst(Place!.Id));
        foreach (var (item, count) in reward.Items) Bring(item, count);
        if (reward.Blueprint is { } plan) BringGear(new(plan.Id, plan.Name, plan.Armor, true));
        if (boss && Place!.Boss?.First is { } once) Run.Haul!.Stories.Add(once.Story);
        if (FloorClearAfter(Run.Dungeon!.Room)) Home.Firsts.Add(FloorFirst);
    }

    private FreeplayCombatReward TripReward(bool boss)
    {
        // The XP of each monster against the party's level (GM Core, "Experience Points").
        int xp = Run.Dungeon!.Here.Foes.Select(name => DungeonFights.Find(DataManager.Instance, name)).OfType<PF2e.Data.EnemyDefinition>()
            .Sum(foe => EncounterXPCalculator.GetCreatureXP(foe.StatBlock.CreatureLevel, Run.Level));
        var gear = FoeGear(sure: boss);
        var items = boss && Place!.Boss?.First is { } once && !HasStory(once.Story) ? new Dictionary<string, int>(once.Items) : new();
        if (gear is { Blueprint: false }) items.Change(new GearLoot(gear.Id).Key, 1);
        return new(xp, HomeXp(xp), boss ? Place!.Boss?.Gold ?? 0 : 0, gear is { Blueprint: true } ? new(gear.Id, gear.Name, gear.Armor) : null,
            FreeplayAchievements.PreviewVictory(Progress, boss ? Run.Current!.Boss : null))
        {
            Items = items,
            Feats = boss && !HasBeatenBoss(Place!) ? FreeplayUnlocks.OpenedBy(TripPlace.BossFirst(Place!.Id), Progress) : [],
        };
    }

    /// <summary>Whether a story is open, or opens when the party gets home.</summary>
    private bool HasStory(string story) => Progress.Stories.Contains(story) || Run.Haul?.Stories.Contains(story) == true;

    /// <summary>Whether someone still lies in the boss's room of this trip's place.</summary>
    public bool HasWounded => Place?.Rescue is { } rescue && !HasStory(rescue.Story);

    /// <summary>Take the wounded hero along and return the name.</summary>
    public string TakeWounded()
    {
        var rescue = Place!.Rescue!;
        Run.Haul!.Stories.Add(rescue.Story);
        Capture();
        return FreeplayRoster.Find(rescue.Hero).Name;
    }

    /// <summary>Whether no room of the floor holds its first monsters any more once this one is won.</summary>
    private bool FloorClearAfter(int won)
    {
        var dungeon = Run.Dungeon!;
        var rooms = dungeon.CurrentFloor.Rooms;
        return Enumerable.Range(0, rooms.Length).All(room => room == won || rooms[room].MonsterXp == 0 || dungeon.State(dungeon.Floor, room).Cleared);
    }
}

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

    public void StartTrip(TripPlace place, int seed, int potions, TripMeal? meal = null)
    {
        StartDungeon(seed, place.Floors, new Random(seed).Next(place.Rooms[0], place.Rooms[1] + 1), place.Theme);
        Run.PlaceLevel = place.Level;
        Run.Haul = new() { Place = place.Id, PotionsBrought = potions, Meal = meal };
        Run.Potions = potions;
        foreach (var hero in Heroes) Home.Of(hero.Id).Kit.Give(hero);
        Capture();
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
        foreach (var build in Run.Party)
        {
            var kept = Progress.BuildFor(build.HeroId);
            if (build.Weapon != kept.Weapon) Own(build.Weapon);
            if (build.OffHand != kept.OffHand) Own(build.OffHand);
            (kept.Weapon, kept.OffHand, kept.Armor) = (build.Weapon, build.OffHand, build.Armor);
            if (returned && build.WizardBook != null) kept.WizardBook = build.WizardBook.Copy();
            var standing = Home.Of(build.HeroId);
            if (Heroes.FirstOrDefault(hero => hero.Id == build.HeroId) is { } hero) standing.Kit = HeroKit.Take(hero, standing.Kit, returned);
        }
        if (returned)
        {
            Progress.Blueprints.UnionWith(haul.Weapons);
            Progress.ArmorBlueprints.UnionWith(haul.Armors);
            foreach (string story in haul.Stories)
                if (!Progress.UnlockStory(story, Trip!.Join)) Progress.Stories.Add(story);
        }
        var end = new TripEnd(returned, Run.Party.Select(build => build.HeroId).ToArray(), returned ? Run.Gold : 0,
            returned ? Run.Potions : Math.Min(Run.Potions, haul.PotionsBrought),
            returned ? haul.Items : new Dictionary<string, int>());
        Progress.Run = null;
        Heroes.Clear();
        SeatParty();
        Notice = "";
        return end;
    }

    /// <summary>A weapon bought on the way and worn home joins the stash.</summary>
    private void Own(string? id)
    {
        if (id != null && FreeplayEquipment.Blueprints.Any(blueprint => blueprint.Id == id)) Progress.Blueprints.Add(id);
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

    /// <summary>Pay the points of a first. 0 when it has paid before.</summary>
    public int PayFirst(string first, int points)
    {
        if (!Home.Firsts.Add(first)) return 0;
        Progress.Points += points;
        return points;
    }

    public bool HasBeatenBoss(TripPlace place) => Home.Firsts.Contains(TripPlace.BossFirst(place.Id));

    private string First(string kind) => $"{kind}:{Place!.Id}";
    private string FloorFirst => $"{First("floor")}:{Run.Dungeon!.Floor + 1}";

    /// <summary>What a secret path found pays.</summary>
    private int PaySecret()
    {
        if (Trip == null) return 0;
        int points = PayFirst(First("secret"), Trip.Points.Secret);
        Run.BankedPoints += points;
        return points;
    }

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

    private void Bring(string item, int count) => Run.Haul!.Items[item] = Run.Haul.Items.GetValueOrDefault(item) + count;

    private string OpenTunnel()
    {
        var tunnel = Place!.Tunnel!;
        Progress.Stories.Add(tunnel.Story);
        int points = PayFirst($"secret:{tunnel.Story}", Trip!.Points.Secret);
        Run.BankedPoints += points;
        return points > 0 ? $"{tunnel.Name} · {points} points" : tunnel.Name;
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
        if (boss) Run.BankedPoints += PayFirst(First("boss"), Trip!.Points.Boss);
        foreach (var (item, count) in reward.Items) Bring(item, count);
        if (boss && Place!.Boss?.First is { } once) Run.Haul!.Stories.Add(once.Story);
        if (FloorClearAfter(Run.Dungeon!.Room)) Run.BankedPoints += PayFirst(FloorFirst, Trip!.Points.Floor);
    }

    private FreeplayCombatReward TripReward(bool boss)
    {
        // The XP of each monster against the party's level (GM Core, "Experience Points").
        int xp = Run.Dungeon!.Here.Foes.Select(name => DungeonFights.Find(DataManager.Instance, name)).OfType<PF2e.Data.EnemyDefinition>()
            .Sum(foe => EncounterXPCalculator.GetCreatureXP(foe.StatBlock.CreatureLevel, Run.Level));
        int points = 0;
        if (boss && !Home.Firsts.Contains(First("boss"))) points += Trip!.Points.Boss;
        if (FloorClearAfter(Run.Dungeon.Room) && !Home.Firsts.Contains(FloorFirst)) points += Trip!.Points.Floor;
        return new(xp, HomeXp(xp), points, boss ? Place!.Boss?.Gold ?? 0 : 0, boss ? FindBlueprintReward() : null,
            FreeplayAchievements.PreviewVictory(Progress, boss ? Run.Current!.Boss : null))
        {
            Items = boss && Place!.Boss?.First is { } once && !HasStory(once.Story) ? once.Items : new Dictionary<string, int>(),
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

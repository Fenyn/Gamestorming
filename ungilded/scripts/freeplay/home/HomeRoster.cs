using System.Collections.Generic;
using System.Linq;
using Ungilded.Gathering;

namespace Ungilded.Freeplay;

/// <summary>What one hero keeps between trips besides the build.</summary>
public sealed class HeroStanding
{
    public int Level { get; set; } = 1;
    /// <summary>XP toward the next level.</summary>
    public int Experience { get; set; }
    /// <summary>The first day the hero can go out again.</summary>
    public int BackOnDay { get; set; }
    public HeroKit Kit { get; set; } = new();
}

/// <summary>Heroes with a level each, and what was done for the first time. A <see cref="FreeplayProgress"/> without one has
/// one level for the whole roster.</summary>
public sealed class HomeRoster
{
    public Dictionary<string, HeroStanding> Heroes { get; set; } = new();
    /// <summary>Building steps that stand, bosses beaten, secrets found and floors cleared.</summary>
    public HashSet<string> Firsts { get; set; } = new();
    /// <summary>The ids of the buildings the game has, built or not.</summary>
    [System.Text.Json.Serialization.JsonIgnore] public IReadOnlySet<string> Buildings { get; set; } = new HashSet<string>();
    /// <summary>Where gear that nobody wears is kept.</summary>
    [System.Text.Json.Serialization.JsonIgnore] public IGearStore? Store { get; set; }
    /// <summary>Chests of a place's last room that were opened, by place id.</summary>
    public Dictionary<string, int> Chests { get; set; } = new();

    /// <param name="step">1 is the first step of the building.</param>
    public static string BuildingFirst(string building, int step) => $"building:{building}:{step}";

    /// <summary>A hero's standing to change.</summary>
    public HeroStanding Of(string heroId) => Heroes.TryGetValue(heroId, out var standing) ? standing : Heroes[heroId] = new();

    /// <summary>A hero's standing to read. One who has not joined reads as new and is not saved.</summary>
    public HeroStanding Peek(string heroId) => Heroes.GetValueOrDefault(heroId) ?? new();

    /// <summary>Seat a hero who joins at the level <paramref name="join"/> names, with no XP.</summary>
    public void Seat(string heroId, IReadOnlyCollection<string> there, JoinLevel join)
    {
        if (join == JoinLevel.Average && there.Count > 0) Of(heroId).Level = (int)there.Average(id => Peek(id).Level);
    }

    public static FreeplayProgress NewProgress(TripRules rules) => new()
    {
        Heroes = rules.StartHeroes.ToHashSet(),
        Party = rules.StartHeroes.Take(FreeplayProgress.PartySize).ToList(),
        Home = new(),
    };
}

/// <summary>What a trip found that is not home yet.</summary>
public sealed class TripHaul
{
    /// <summary>The <see cref="TripPlace"/> of the trip.</summary>
    public string Place { get; set; } = "";
    /// <summary>Finds that no hero has taken yet, by item id. A save from before the packs has its whole haul here.</summary>
    public Dictionary<string, int> Items { get; set; } = new();
    /// <summary>What each hero carries of the finds and the potions, by hero id.</summary>
    public Dictionary<string, Dictionary<string, int>> Packs { get; set; } = new();
    /// <summary>What was struck loose and nobody took, by room. It counts as no find and stays behind when the trip ends.</summary>
    public Dictionary<string, List<GroundItem>> Ground { get; set; } = new();
    /// <summary>Story ids that open when the party gets home.</summary>
    public HashSet<string> Stories { get; set; } = new();
    /// <summary>Blueprints of weapons and shields.</summary>
    public HashSet<string> Weapons { get; set; } = new();
    /// <summary>Blueprints of armor.</summary>
    public HashSet<string> Armors { get; set; } = new();
    /// <summary>Potions the party set out with.</summary>
    public int PotionsBrought { get; set; }
    public TripMeal? Meal { get; set; }

    /// <summary>Every find, carried or not. The potions of the run are counted by <see cref="FreeplayRun.Potions"/>, so they are not in it,
    /// and a hero's own starting weapon is no find.</summary>
    public Dictionary<string, int> All(string potion)
    {
        var all = new Dictionary<string, int>();
        foreach (var (item, count) in (Packs ?? new()).Values.Where(pack => pack != null).Append(Items ?? new()).SelectMany(items => items))
            if (item != potion && GearLoot.Parse(item) is not { Own: true } && count > 0) all.Change(item, count);
        return all;
    }

    /// <summary>Drop counts that can't be, and take the packs of heroes who are not on the trip off them.</summary>
    /// <param name="log">Takes a line for each repair.</param>
    public void Mend(IReadOnlyCollection<string> party, System.Action<string>? log = null)
    {
        (Items, Packs, Ground) = (Items ?? new(), Packs ?? new(), GroundItems.Mended(Ground, log));
        foreach (string hero in Packs.Keys.Where(hero => Packs[hero] == null || !party.Contains(hero)).ToList())
        {
            foreach (var (item, count) in Packs[hero] ?? new()) if (count > 0) Items.Change(item, count);
            Packs.Remove(hero);
            log?.Invoke($"the pack of '{hero}', who is not on the trip, went back to the finds");
        }
        foreach (var items in Packs.Values.Append(Items))
            foreach (string item in items.Keys.Where(item => items[item] <= 0).ToList())
            {
                log?.Invoke($"the trip had {items[item]} of '{item}', which was dropped");
                items.Remove(item);
            }
    }
}

/// <summary>What a trip leaves with the heroes and the stash when it ends. Doing it twice changes nothing more.</summary>
public static class TripKeeping
{
    /// <summary>The heroes keep what they wear.</summary>
    public static void KeepWornGear(this FreeplayProgress progress, FreeplayRun run)
    {
        foreach (var build in (run.Party ?? new()).Where(build => FreeplayRoster.Has(build.HeroId)))
        {
            var kept = progress.BuildFor(build.HeroId);
            (kept.Weapon, kept.OffHand, kept.Armor) = (build.Weapon, build.OffHand, build.Armor);
        }
    }

    /// <summary>Learn the blueprints and open the stories the trip found.</summary>
    public static void KeepFinds(this FreeplayProgress progress, TripHaul haul, JoinLevel join)
    {
        progress.Blueprints.UnionWith(haul.Weapons ?? new());
        progress.ArmorBlueprints.UnionWith(haul.Armors ?? new());
        foreach (string story in haul.Stories ?? new())
            if (!progress.UnlockStory(story, join)) progress.Stories.Add(story);
    }
}

/// <summary>What the party ate before it set out. It lasts the whole trip.</summary>
/// <param name="TempHp">Temporary Hit Points of each hero at the start of every fight.</param>
/// <param name="Heal">Hit Points each hero gets back after every fight won.</param>
public sealed record TripMeal(string Name, int TempHp, int Heal)
{
    [System.Text.Json.Serialization.JsonIgnore]
    public string Does => TempHp > 0 ? $"{TempHp} temporary HP in every fight" : $"{Heal} HP back after every fight";
}

/// <summary>How a trip ended.</summary>
/// <param name="Gold">Gold that reaches home.</param>
/// <param name="Potions">Potions that reach home.</param>
/// <param name="Items">Stash items that reach home.</param>
public sealed record TripEnd(bool Returned, IReadOnlyList<string> Party, IReadOnlyList<string> Dead, int Gold, int Potions, IReadOnlyDictionary<string, int> Items);

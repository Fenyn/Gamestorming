using System.Collections.Generic;
using System.Linq;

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
    /// <summary>Stash items by id.</summary>
    public Dictionary<string, int> Items { get; set; } = new();
    /// <summary>Story ids that open when the party gets home.</summary>
    public HashSet<string> Stories { get; set; } = new();
    public HashSet<string> Weapons { get; set; } = new();
    public HashSet<string> Armors { get; set; } = new();
    /// <summary>Potions the party set out with.</summary>
    public int PotionsBrought { get; set; }
    public TripMeal? Meal { get; set; }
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
public sealed record TripEnd(bool Returned, IReadOnlyList<string> Party, int Gold, int Potions, IReadOnlyDictionary<string, int> Items);

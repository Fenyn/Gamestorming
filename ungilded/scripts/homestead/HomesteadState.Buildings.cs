using System.Collections.Generic;
using System.Linq;
using Ungilded.Freeplay;

namespace Ungilded.Homestead;

/// <summary>What the farm's items and gold buy: buildings, meals, tools, and the trade at the cart or the trading post.</summary>
public sealed partial class HomesteadState
{
    private readonly HashSet<string> _felled = new();
    private readonly List<string> _news = new();

    public Buildings Buildings { get; }

    /// <summary>The trees over the north path that are down, by id.</summary>
    public IReadOnlySet<string> Felled => _felled;

    /// <summary>The id of the meal that goes on the next trip, or null.</summary>
    public string? Meal { get; private set; }

    /// <summary>The last day a meal was cooked.</summary>
    public int MealDay { get; private set; }

    public bool CookedToday => MealDay == Clock.Day;

    public bool HasShop => Buildings[Buildings.Data.Shop.Project].Stage > 0;

    public bool CartIsHere => !HasShop && Buildings.Data.Cart.IsHere(Clock.Day, Clock.Minute);

    /// <summary>The prices of whoever trades here now.</summary>
    public IPrices Market => HasShop ? Buildings.Data.Shop : Buildings.Data.Cart;

    public bool Has(IReadOnlyDictionary<string, int> cost, int gold = 0) => Gold >= gold && cost.All(c => Count(c.Key) >= c.Value);

    /// <summary>Whether the planning board has the project.</summary>
    public bool Knows(ProjectData project) => project.Story == null || Roster.Stories.Contains(project.Story);

    public bool CanBuild(ProjectData project) => Knows(project) && !Buildings[project.Id].Underway && Buildings.Next(project) is { } next && Has(next.Cost, next.Gold);

    /// <summary>Pay for the next step. It stands in the morning.</summary>
    public bool Build(ProjectData project)
    {
        if (!CanBuild(project)) return false;
        var next = Buildings.Next(project)!;
        Pay(next.Cost, next.Gold);
        Buildings[project.Id].Underway = true;
        return true;
    }

    public bool CanCook(MealData meal) => Meal == null && !CookedToday && Buildings[Buildings.Data.Kitchen].Stage >= meal.Stage && Has(meal.Needs);

    public bool Cook(MealData meal)
    {
        if (!CanCook(meal)) return false;
        Pay(meal.Needs, 0);
        (Meal, MealDay) = (meal.Id, Clock.Day);
        return true;
    }

    /// <summary>Hand over the meal for a trip.</summary>
    public MealData? TakeMeal()
    {
        var meal = Buildings.Data.Meals.FirstOrDefault(m => m.Id == Meal);
        Meal = null;
        return meal;
    }

    public bool CanMake(CraftData craft) => Count(craft.Id) == 0 && Buildings[Buildings.Data.Forge].Stage >= craft.Stage && Has(craft.Cost, craft.Gold);

    /// <summary>Make a tool. It takes the slot of the one it replaces.</summary>
    public bool Make(CraftData craft)
    {
        if (!CanMake(craft)) return false;
        Pay(craft.Cost, craft.Gold);
        if (craft.Replaces is { } old)
        {
            Pack.Replace(old, craft.Id);
            _items[old] = 0;
        }
        Add(craft.Id, 1);
        return true;
    }

    /// <summary>Cut down a tree over the north path. True when it was the last one.</summary>
    public bool Fell(string tree)
    {
        var woods = Buildings.Data.Hardwoods;
        if (!_felled.Add(tree)) return false;
        Add(woods.Item, woods.Gives);
        if (!woods.Trees.All(_felled.Contains)) return false;
        Roster.Stories.Add(woods.Story);
        return true;
    }

    /// <summary>Take what waits at a building into the stash. False when nothing does.</summary>
    public bool Collect(string project)
    {
        if (Buildings.Take(project) is not { } got) return false;
        Add(got.Item, got.Count);
        return true;
    }

    public bool Sell(string item, int count)
    {
        if (count <= 0 || Count(item) < count || !Market.Buys.TryGetValue(item, out int price)) return false;
        Add(item, -count);
        Earn(price * count);
        return true;
    }

    public bool Buy(string item, int count)
    {
        if (count <= 0 || !Market.Sells.TryGetValue(item, out int price) || Gold < price * count || Data.Tool(item) != null && (count > 1 || Count(item) > 0)) return false;
        Earn(-price * count);
        Add(item, count);
        return true;
    }

    private void Pay(IReadOnlyDictionary<string, int> cost, int gold)
    {
        foreach (var (item, count) in cost) Add(item, -count);
        Earn(-gold);
    }

    /// <summary>What finished buildings opened since the last call, or null.</summary>
    public string? TakeNews()
    {
        if (_news.Count == 0) return null;
        string news = string.Join(" · ", _news);
        _news.Clear();
        return news;
    }

    /// <summary>The night's work: each new step does what its data says.</summary>
    private void FinishBuildings()
    {
        foreach (var project in Buildings.EndDay())
        {
            int stage = Buildings[project.Id].Stage;
            string first = HomeRoster.BuildingFirst(project.Id, stage);
            if (Heroes.Firsts.Add(first) && FreeplayUnlocks.OpenedBy(first, Roster) is { Count: > 0 } feats)
                _news.Add($"{project.Name}: {string.Join(", ", feats)}");
        }
    }
}

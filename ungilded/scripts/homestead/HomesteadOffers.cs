using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>What the planning board, the kitchen, the smithy and whoever trades have to offer now.</summary>
public sealed class HomesteadOffers
{
    private const string Coin = "coin";

    private readonly HomesteadState _state;
    private readonly ItemIconCatalog _icons;
    private readonly Func<string, string> _name;

    public HomesteadOffers(HomesteadState state, ItemIconCatalog icons, Func<string, string> name) => (_state, _icons, _name) = (state, icons, name);

    private BuildingData Data => _state.Buildings.Data;

    public OfferBook Board() => new("Planning board", $"Unlock points: {_state.Roster.Points}", Data.Projects.Where(_state.Knows).Select(Plan).ToList());

    private OfferView Plan(ProjectData project)
    {
        var standing = _state.Buildings[project.Id];
        string name = project.Stages.Count > 1 && standing.Stage > 0 ? $"{project.Name} {Math.Min(standing.Stage + 1, project.Stages.Count)}" : project.Name;
        if (_state.Buildings.Next(project) is not { } next) return new(name, project.Stages[^1].Does, null, [], [], "Built");
        if (standing.Underway) return new(name, next.Does, null, [], [], "Ready in the morning");
        return new(name, next.Does, null, Costs(next.Cost, next.Gold), [new("Build", _state.CanBuild(project), () => _state.Build(project))]);
    }

    public OfferBook Kitchen()
    {
        var packed = Data.Meals.FirstOrDefault(m => m.Id == _state.Meal);
        string fact = packed != null ? $"Packed: {packed.Name}" : _state.CookedToday ? "Cooked today" : "";
        return new("Kitchen", fact, Data.Meals.Where(m => m.Stage <= _state.Buildings[Data.Kitchen].Stage).Select(meal => new OfferView(meal.Name,
            new Freeplay.TripMeal(meal.Name, meal.TempHp, meal.Heal).Does, _icons.For(meal.Id), Needs(meal.Needs),
            [new("Cook", _state.CanCook(meal), () => _state.Cook(meal))])).ToList());
    }

    public OfferBook Forge() => new("Smithy", $"Gold: {_state.Gold}", Data.Crafts.Where(c => c.Stage <= _state.Buildings[Data.Forge].Stage).Select(craft =>
    {
        string name = _state.Data.Tool(craft.Id)!.Name;
        return _state.Count(craft.Id) > 0 ? new OfferView(name, craft.Does, _icons.For(craft.Id), [], [], "Made")
            : new OfferView(name, craft.Does, _icons.For(craft.Id), Costs(craft.Cost, craft.Gold), [new("Make", _state.CanMake(craft), () => _state.Make(craft))]);
    }).ToList());

    public OfferBook Market()
    {
        var prices = _state.Market;
        var sells = prices.Sells.Select(ware => new OfferView(_name(ware.Key), "", _icons.For(ware.Key), [Price(ware.Value)],
            [Act("Buy 1", ware.Key, 1), Act("Buy 5", ware.Key, 5)]));
        var buys = prices.Buys.Where(ware => _state.Count(ware.Key) > 0).Select(ware =>
        {
            int count = _state.Count(ware.Key);
            return new OfferView($"{_name(ware.Key)} ({count})", "", _icons.For(ware.Key), [Price(ware.Value)],
                [new("Sell 1", true, () => _state.Sell(ware.Key, 1)), new("Sell all", true, () => _state.Sell(ware.Key, count))]);
        });
        return new(_state.HasShop ? Data.Project(Data.Shop.Project).Name : "Passing cart", $"Gold: {_state.Gold}", buys.Concat(sells).ToList());

        OfferAct Act(string word, string item, int count) => new(word, _state.Gold >= prices.Sells[item] * count, () => _state.Buy(item, count));
    }

    private List<AmountView> Costs(IReadOnlyDictionary<string, int> items, int gold)
    {
        var cost = Needs(items);
        if (gold > 0) cost.Add(Need(Coin, "Gold", _state.Gold, gold));
        return cost;
    }

    private AmountView Price(int gold) => new(_icons.For(Coin), "Gold", gold.ToString());

    private List<AmountView> Needs(IReadOnlyDictionary<string, int> cost) => cost.Select(c => Need(c.Key, _name(c.Key), _state.Count(c.Key), c.Value)).ToList();

    private AmountView Need(string icon, string name, int have, int need) => new(_icons.For(icon), name, $"{have}/{need}", have < need);
}

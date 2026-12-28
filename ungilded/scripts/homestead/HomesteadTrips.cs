using System;
using Godot;
using Ungilded.Freeplay;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>Trips out of the homestead: the setup screens and the dungeon run on the homestead's save and clock.</summary>
public partial class HomesteadTrips : FreeplayHome
{
    [Export(PropertyHint.File, "*.json")] public string DataFile { get; set; } = "";
    [Export(PropertyHint.File, "*.json")] public string TripFile { get; set; } = "";
    [Export(PropertyHint.File, "*.json")] public string BuildingFile { get; set; } = "";
    [Export] public string SaveFile { get; set; } = "";
    [Export(PropertyHint.File, "*.tscn")] public string HomesteadPath { get; set; } = "";
    [Export] public PackedScene LoadingScene { get; set; } = null!;

    private HomesteadStore? _store;

    private HomesteadStore Store => _store ??= new HomesteadStore(DataFile, TripFile, BuildingFile, SaveFile);
    private HomesteadState State => Store.State;

    public override TripRules Rules => Store.Rules;

    public override (string Day, string Time) Now => (State.Clock.DayText(State.Clock.Day), State.Clock.TimeText);

    public override FreeplayProgress Open() => State.Roster;

    public override void Save(FreeplayProgress progress)
    {
        State.FollowTrip(progress.Run is { } run ? run.Hours * 60 + run.PreparationMinutes : null);
        Store.Save();
    }

    public override string? Absence(string heroId)
    {
        int back = State.Heroes.Peek(heroId).BackOnDay;
        return State.Clock.Day < back ? $"Until {State.Clock.DayText(back)}" : null;
    }

    public override int TakePotions()
    {
        int potions = CountOf(Rules.Potion);
        State.Add(Rules.Potion, -potions);
        return potions;
    }

    public override TripMeal? TakeMeal() => State.TakeMeal() is { } meal ? new(meal.Name, meal.TempHp, meal.Heal) : null;

    public override int CountOf(string item) => State.Count(item);

    public override void Leave() => GoHome(YardArrival.Road);

    public override void End(TripEnd end)
    {
        State.Earn(end.Gold);
        State.Add(Rules.Potion, end.Potions);
        foreach (var (item, count) in end.Items) State.Add(item, count);
        if (!end.Returned)
            foreach (string id in end.Party) State.Heroes.Of(id).BackOnDay = State.Clock.Day + Rules.RestDays;
        State.FollowTrip(null);
        GoHome(YardArrival.Party);
    }

    private async void GoHome(YardArrival arrival)
    {
        State.Arrival = arrival;
        Store.Save();
        try
        {
            // An old run ends while its own loading screen is still up.
            while (LoadingScreen.Current != null)
            {
                await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
                if (!IsInsideTree()) return;
            }
            LoadingScreen.Change(LoadingScene, GetTree(), HomesteadPath, HomesteadPath);
        }
        catch (Exception e)
        {
            GD.PushError($"[Homestead] the way home failed: {e}");
        }
    }
}

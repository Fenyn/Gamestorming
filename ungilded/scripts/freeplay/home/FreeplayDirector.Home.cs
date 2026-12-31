using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;
using Ungilded.UI;

namespace Ungilded.Freeplay;

/// <summary>Trips from a <see cref="FreeplayHome"/>.</summary>
public partial class FreeplayDirector
{
    /// <summary>Where trips start and end. Null is Freeplay with its own save.</summary>
    [Export] public FreeplayHome? Home { get; set; }

    private const string StashWord = "Storage", HomeWord = "Homestead", RoadWord = "West road";

    private void WireHome()
    {
        if (Home == null) return;
        WirePacks();
        Pickup?.Wire(() => Session, () => FieldIsFree, Save, Guard);
        (_setup.LibraryWord, _setup.LeaveWord, _setup.AsksToLeave) = (StashWord, HomeWord, false);
        GetNode<Button>("%AbandonYes").TooltipText = "The party loses the trip's gold and finds, and rests for "
            + $"{Home.Rules.RestDays} days. XP and worn gear stay.";
        (StartingLevelXp, TravelRestHours, CampRestHours) = (Home.Rules.LevelXp, Home.Rules.LongRestHours, Home.Rules.LongRestHours);
    }

    /// <summary>End the run by a return, a defeat or the player's choice, and go back to where runs start.</summary>
    private void EndRun(bool returned, bool abandoned = false)
    {
        if (Home != null)
        {
            Save();
            Home.End(Session.EndTrip(returned));
            return;
        }
        if (abandoned) Session.Abandon(); else Session.Finish(returned);
        Save();
        ShowCamp();
    }

    /// <summary>A trip from home that can't be opened ends as a return, or as a defeat when it was one. Any other fault is shown.</summary>
    private void GiveUpTrip(Exception e)
    {
        if (Home == null || !_loaded || Session.Progress.Run is not { } run) { ShowFault(e); return; }
        GD.PushError($"[Freeplay] the trip cannot go on, so the party goes home: {e}");
        Home.KeepTrip();
        bool returned = !run.Defeated && run.PendingOutcome != false;
        TripEnd end;
        try { end = Session.EndTrip(returned); }
        catch (Exception worse)
        {
            GD.PushError($"[Freeplay] the trip did not end by its rules, so only what can be read comes home: {worse}");
            end = Session.SalvageTrip(run, returned);
        }
        Home.End(end);
    }

    /// <summary>Tell the player what happened to the save. It waits for a screen that can show it, so not behind a load or in a fight.</summary>
    private void ShowSaveNotice()
    {
        if (Home == null || !_loaded || LoadingScreen.Current != null || !_ui.Visible && !FieldIsFree || Home.TakeNotice() is not { } text) return;
        if (!_ui.Visible) Field!.Say(text);
        else if (_setup.Visible) _setup.ShowNotice(text);
        else _notice.Present(text);
    }

    private void EmbarkFromHome()
    {
        if (Home!.Barred != null || Session.Progress.Party.Any(id => Home.Absence(id) != null)) return;
        var places = Session.Places;
        if (places.Count == 1) SetOut(places[0]);
        else ShowPlaces(places, places[^1]);
    }

    /// <summary>Where the road leads.</summary>
    private void ShowPlaces(IReadOnlyList<TripPlace> places, TripPlace picked)
    {
        OpenLibrary();
        _library.Open(RoadWord, "", places.Select(place => new LibraryLine(place.Id, place.Name, $"Level {place.Level}")).ToArray(), picked.Id, id =>
        {
            var place = places.First(open => open.Id == id);
            var facts = new List<LibraryFact>
            {
                new("Level", $"{place.Level}", "The level of the monsters and of the skill checks."), new("Floors", $"{place.Floors}"),
                new("Rooms", place.Rooms[0] == place.Rooms[1] ? $"{place.Rooms[0]}" : $"{place.Rooms[0]} to {place.Rooms[1]}"),
            };
            if (Session.HasBeatenBoss(place)) facts.Add(new("Boss", "Beaten"));
            return new(place.Name, "", facts, [new("Haul", string.Join("\n", place.Haul.SelectMany(material => material.Items).Distinct().Select(Home!.Rules.ItemName)))]);
        }, "Depart", id => Guard(() => SetOut(places.First(place => place.Id == id))));
    }

    private void SetOut(TripPlace place)
    {
        Home!.KeepPotions(Session.StartTrip(place, Random.Shared.Next(), Home.TakePotions(), Home.TakeMeal()));
        Save();
        ShowRun();
    }

    private void ShowStash() => Home!.ShowStorage(() => Guard(ShowCamp));

    private void PresentTripStats(FreeplayRun run)
    {
        var (day, time) = Home!.Now;
        _dayTile.Present(day);
        _timeTile.Present(time);
        _levelTile.Present($"{run.Level}", null, string.Join("\n", run.Party.Select(build => $"{FreeplayRoster.Find(build.HeroId).Name}: level {run.LevelOf(build.HeroId)}")));
        _goldTile.Present($"{run.Gold}", null, "Gold of this trip. The party loses it when it is beaten.");
    }

    private void ShowTripFacts(FreeplayRun run)
    {
        AddPairs(_left, ("Victories", $"{run.Wins}", ""), ("XP", $"{run.Experience}", ""));
        if (run.Haul?.Meal is { } meal) AddPairs(_left, ("Meal", meal.Name, meal.Does));
        if (run.Haul is not { } haul || haul.All(Home!.Rules.Potion) is var found && found.Count + haul.Weapons.Count + haul.Armors.Count == 0) return;
        CampHeading(_left, "Haul");
        var gear = haul.Weapons.Select(id => GearCatalog.Find(id)?.Name ?? id)
            .Concat(FreeplayEquipment.ArmorBlueprints.Where(item => haul.Armors.Contains(item.Id)).Select(item => item.Name)).Select(name => $"Blueprint: {name}");
        AddPairs(_left, found.Select(item => (Home!.Rules.ItemName(item.Key), $"{item.Value}", "")).Concat(gear.Select(name => (name, "", ""))).ToArray());
    }

    private CombatResultsView TripRewards(FreeplayCombatReward reward)
    {
        var figures = new List<FigureView> { new("XP", $"+{reward.PartyXp}") };
        if (reward.Gold > 0) figures.Add(new("Gold", $"+{reward.Gold}"));
        figures.AddRange(reward.Items.Select(item => new FigureView(Home!.Rules.ItemName(item.Key), $"+{item.Value}")));
        if (Session.Progress.Heroes.Count > Session.Run.Party.Count) figures.Add(new("XP at home", $"+{reward.RosterXp}"));
        var party = Session.Run.Party.Select(build => build.HeroId).ToArray();
        ResultXpRow After(string id)
        {
            var (level, xp) = Session.XpAfter(id, reward.PartyXp);
            return new(id, FreeplayRoster.Find(id).Name, Session.Progress.LevelOf(id), level, xp, StartingLevelXp, level >= MaximumLevel);
        }
        var levels = Session.Progress.Heroes.Except(party).Select(After).Where(hero => hero.Level != hero.Was)
            .Select(hero => new FigureView(hero.Name, $"{hero.Level}") { Before = $"{hero.Was}" }).ToArray();
        var unlocks = new List<DetailFieldValue>();
        if (reward.Blueprint is { } found) unlocks.Add(new("Blueprint", found.Name));
        unlocks.AddRange(reward.Feats.Select(name => new DetailFieldValue("Feat", name)));
        foreach (var achievement in reward.Achievements)
            unlocks.AddRange(achievement.Rewards.Select(name => new DetailFieldValue("Reward", name)));
        return new() { Figures = figures, HeroXp = party.Select(After).ToArray(), LevelChanges = levels, Unlocks = unlocks };
    }
}

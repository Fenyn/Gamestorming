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

    private const string StashWord = "Stash", HomeWord = "Homestead", RoadWord = "West road";

    private void WireHome()
    {
        if (Home == null) return;
        (_setup.LibraryWord, _setup.LeaveWord) = (StashWord, HomeWord);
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

    private void EmbarkFromHome()
    {
        if (Session.Progress.Party.Any(id => Home!.Absence(id) != null)) return;
        var places = Session.Places;
        if (places.Count == 1) SetOut(places[0]);
        else ShowPlaces(places, places[^1]);
    }

    /// <summary>Where the road leads.</summary>
    private void ShowPlaces(IReadOnlyList<TripPlace> places, TripPlace picked)
    {
        CampDetail(RoadWord, "", true);
        var group = new ButtonGroup();
        foreach (var place in places)
            _assembly.AddChoice(_assembly.Left, place.Name, $"Level {place.Level}", "", place == picked, group, () => ShowPlaces(places, place));
        CampHeading(_assembly.Middle, picked.Name);
        AddPairs(_assembly.Middle, ("Level", $"{picked.Level}", "The level of the monsters and of the skill checks."),
            ("Floors", $"{picked.Floors}", ""), ("Rooms", picked.Rooms[0] == picked.Rooms[1] ? $"{picked.Rooms[0]}" : $"{picked.Rooms[0]} to {picked.Rooms[1]}", ""));
        if (Session.HasBeatenBoss(picked)) AddPairs(_assembly.Middle, ("Boss", "Beaten", ""));
        CampHeading(_assembly.Middle, "Haul");
        foreach (string item in picked.Haul.SelectMany(material => material.Items).Distinct()) CampContext(_assembly.Middle, Home!.Rules.ItemName(item));
        Button(_assembly.Right, "Depart", () => SetOut(picked));
    }

    private void SetOut(TripPlace place)
    {
        Session.StartTrip(place, Random.Shared.Next(), Home!.TakePotions(), Home.TakeMeal());
        Save();
        ShowRun();
    }

    private void ShowStash()
    {
        CampDetail(StashWord, "", true);
        var groups = Home!.Rules.Stash;
        for (int n = 0; n < groups.Length; n++)
        {
            var side = n * 2 < groups.Length ? _assembly.Left : _assembly.Middle;
            CampHeading(side, groups[n].Heading);
            AddPairs(side, groups[n].Items.Where(item => !item.WhenOwned || Home.CountOf(item.Id) > 0).Select(item => (item.Name, $"{Home.CountOf(item.Id)}", "")).ToArray());
        }
        CampHeading(_assembly.Right, "Gear");
        var progress = Session.Progress;
        foreach (string name in FreeplayEquipment.Blueprints.Where(item => progress.Blueprints.Contains(item.Id)).Select(item => item.Name)
            .Concat(FreeplayEquipment.ArmorBlueprints.Where(item => progress.ArmorBlueprints.Contains(item.Id)).Select(item => item.Name)).OrderBy(name => name))
            CampContext(_assembly.Right, name);
    }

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
        AddPairs(_left, ("Victories", $"{run.Wins}", ""), ("XP", $"{run.Experience}", ""), ("Points", $"{run.BankedPoints}", ""));
        if (run.Haul?.Meal is { } meal) AddPairs(_left, ("Meal", meal.Name, meal.Does));
        if (run.Haul is not { } haul || haul.Items.Count + haul.Weapons.Count + haul.Armors.Count == 0) return;
        CampHeading(_left, "Haul");
        var gear = FreeplayEquipment.Blueprints.Where(item => haul.Weapons.Contains(item.Id)).Select(item => item.Name)
            .Concat(FreeplayEquipment.ArmorBlueprints.Where(item => haul.Armors.Contains(item.Id)).Select(item => item.Name));
        AddPairs(_left, Home!.Rules.Stash.SelectMany(group => group.Items).Where(item => haul.Items.ContainsKey(item.Id))
            .Select(item => (item.Name, $"{haul.Items[item.Id]}", "")).Concat(gear.Select(name => (name, "", ""))).ToArray());
    }

    private CombatResultsView TripRewards(FreeplayCombatReward reward)
    {
        var figures = new List<FigureView> { new("XP", $"+{reward.PartyXp}") };
        if (reward.Gold > 0) figures.Add(new("Gold", $"+{reward.Gold}"));
        figures.AddRange(reward.Items.Select(item => new FigureView(Home!.Rules.ItemName(item.Key), $"+{item.Value}")));
        if (reward.Points > 0) figures.Add(new("Unlock points", $"+{reward.Points}"));
        if (Session.Progress.Heroes.Count > Session.Run.Party.Count) figures.Add(new("XP at home", $"+{reward.RosterXp}"));
        var levels = Session.Progress.Heroes.Select(id => (Id: id, Was: Session.Progress.LevelOf(id), Now: Session.XpAfter(id, reward.PartyXp).Level))
            .Where(hero => hero.Now != hero.Was).Select(hero => new FigureView(FreeplayRoster.Find(hero.Id).Name, $"{hero.Now}") { Before = $"{hero.Was}" }).ToArray();
        var unlocks = new List<DetailFieldValue>();
        if (reward.Blueprint is { } found) unlocks.Add(new("Gear", found.Name));
        foreach (var achievement in reward.Achievements)
            unlocks.AddRange(achievement.Rewards.Select(name => new DetailFieldValue("Reward", name)));
        // The bar shows the hero who is nearest to a level.
        var next = Session.Run.Party.Select(build => (build.HeroId, After: Session.XpAfter(build.HeroId, reward.PartyXp)))
            .Where(hero => hero.After.Level < MaximumLevel).OrderByDescending(hero => hero.After.Experience).FirstOrDefault();
        return new()
        {
            Figures = figures, LevelChanges = levels, Unlocks = unlocks,
            Progress = next.HeroId == null ? null : (double)next.After.Experience / StartingLevelXp,
            ProgressLabel = next.HeroId == null ? "" : $"{FreeplayRoster.Find(next.HeroId).Name} level {next.After.Level}     {next.After.Experience} / {StartingLevelXp} XP",
        };
    }
}

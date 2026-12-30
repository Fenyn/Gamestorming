using System;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;
using Ungilded.Story;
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

    /// <summary>Where the player goes when the homestead does not open.</summary>
    [Export(PropertyHint.File, "*.tscn")] public string TitlePath { get; set; } = "";
    [Export] public PackedScene LoadingScene { get; set; } = null!;

    /// <summary>What a new game plays on black before the hero is made: the pages, then the talk.</summary>
    [Export] public DialogueSequence OpeningWords { get; set; } = null!;
    [Export] public DialogueSequence OpeningTalk { get; set; } = null!;
    [Export] public FadeOverlay Black { get; set; } = null!;
    [Export] public NarrationScreen Narration { get; set; } = null!;
    [Export] public DialogueBox Speech { get; set; } = null!;
    [Export] public float FadeSeconds { get; set; } = 0.8f;

    /// <summary>The hero id of each speaker, and the sprite folder of one who is no hero.</summary>
    [Export] public Godot.Collections.Dictionary<string, StringName> Speakers { get; set; } = new();
    [Export] public Godot.Collections.Dictionary<string, string> Faces { get; set; } = new();

    [Export] public StoragePage Storage { get; set; } = null!;

    private HomesteadStore? _store;

    private HomesteadStore Store => _store ??= new HomesteadStore(DataFile, TripFile, BuildingFile, SaveFile);
    private HomesteadState State => Store.State;

    public override TripRules Rules => Store.Rules;

    public override (string Day, string Time) Now => (State.Clock.DayText(State.Clock.Day), State.Clock.TimeText);

    /// <summary>The setup screens are open to make the player's own hero, so they go back to where the day starts.</summary>
    private bool _creating;

    public override FreeplayProgress Open()
    {
        _creating = OwnHeroes.Creating(State.Roster);
        return State.Roster;
    }

    public override void OpenSetup(Action show)
    {
        if (_creating && State.IntroPending) _ = PlayOpening(show);
        else show();
    }

    private async Task PlayOpening(Action show)
    {
        Black.SetOpaque(true);
        try
        {
            if (!await LoadingScreen.Gone(this)) return;
            await Narration.Play(OpeningWords);
            if (!IsInstanceValid(this) || !IsInsideTree()) return;
            Speech.Portraits = SpeakerPortraits.OfTalk(OpeningTalk, Speakers, Faces);
            await Speech.Play(OpeningTalk);
        }
        catch (Exception e)
        {
            GD.PushError($"[Homestead] the opening failed: {e}");
        }
        if (!IsInstanceValid(this) || !IsInsideTree()) return;
        try
        {
            show();
        }
        catch (Exception e)
        {
            GD.PushError($"[Homestead] the setup did not open: {e}");
        }
        await Black.FadeOut(FadeSeconds);
    }

    public override void Save(FreeplayProgress progress)
    {
        State.FollowTrip(progress.Run is { } run ? run.Hours * 60 + run.PreparationMinutes : null);
        Store.Save();
    }

    public override string? TakeNotice() => HomesteadStore.TakeNotice();

    public override void KeepTrip() => Store.KeepTrip();

    public override string? Absence(string heroId)
    {
        int back = State.Heroes.Peek(heroId).BackOnDay;
        return State.Clock.Day < back ? $"Until {State.Clock.DayText(back)}" : null;
    }

    public override string? Barred => State.WhyFull;

    public override void ShowStorage(Action closed) => Storage.Open(State, Rules.ItemName, () =>
    {
        Store.Save();
        closed();
    });

    public override int TakePotions()
    {
        int potions = CountOf(Rules.Potion);
        State.Add(Rules.Potion, -potions);
        return potions;
    }

    public override void KeepPotions(int count) => State.Add(Rules.Potion, count);

    public override TripMeal? TakeMeal() => State.TakeMeal() is { } meal ? new(meal.Name, meal.TempHp, meal.Heal) : null;

    public override int CountOf(string item) => State.Count(item);

    public override int GearPrice(string id) => State.PostPrice(id);

    public override void Leave() => GoHome(_creating ? YardArrival.Camp : YardArrival.Road);

    public override void End(TripEnd end)
    {
        State.Earn(end.Gold);
        State.Add(Rules.Potion, end.Potions);
        foreach (var (item, count) in end.Items) State.Add(item, count);
        // Everyone rests after a lost trip. After any other, only the heroes who died on it.
        foreach (string id in end.Returned ? end.Dead : end.Party)
            State.Heroes.Of(id).BackOnDay = State.Clock.Day + Rules.RestDays;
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
            if (!await LoadingScreen.Gone(this)) return;
            LoadingScreen.Change(LoadingScene, GetTree(), HomesteadPath, TitlePath);
            if (!await LoadingScreen.Gone(this)) return;
            GD.PushError($"[Homestead] {HomesteadPath} did not open.");
        }
        catch (Exception e)
        {
            GD.PushError($"[Homestead] the way home failed: {e}");
        }
        // The trip is over and saved, so nothing is left to do on this scene.
        if (IsInstanceValid(this) && IsInsideTree()) GetTree().ChangeSceneToFile(TitlePath);
    }
}

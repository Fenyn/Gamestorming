using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Data;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>Shows the heroes at home where their day has them on the map the party is on. The clock alone decides where that is, so they
/// are in the right place after a night, a trip or a load, and stand still while it is stopped.</summary>
public partial class HeroRounds : Node
{
    [Export] public FieldSegment Field { get; set; } = null!;
    [Export(PropertyHint.File, "*.json")] public string ScheduleFile { get; set; } = "";
    [Export] public PackedScene PersonScene { get; set; } = null!;

    /// <summary>The sprite folder of a hero who wears something else at home, by hero id.</summary>
    [Export] public Godot.Collections.Dictionary<string, string> Outfits { get; set; } = new();

    /// <summary>Physics frames before the things of a map that was just built can be bumped into.</summary>
    [Export] public int FramesToSettle { get; set; } = 2;

    private readonly Dictionary<string, HeroRound> _here = new();
    private readonly Dictionary<string, HeroDay> _days = new();

    /// <summary>Who is with the player, and the list it was read from.</summary>
    private HashSet<string> _party = new();
    private IReadOnlyList<StringName>? _walking;
    private HeroSchedules? _schedules;
    private HomesteadState _state = null!;
    private RoundsGround? _ground;
    private string? _map;
    private int _day, _wait;
    private double _shown;

    /// <summary>The heroes with a list of their own.</summary>
    public IEnumerable<string> Scheduled => _schedules?.Heroes.Keys.Where(id => id != HeroSchedules.Anyone) ?? [];

    public void Open(HomesteadState state)
    {
        _state = state;
        try
        {
            _schedules = HeroSchedules.Parse(FileAccess.GetFileAsString(ScheduleFile), state.Buildings.States.Keys.ToHashSet(), out var problems);
            foreach (string problem in problems) GD.PushError($"[Schedules] {problem}");
        }
        catch (Exception e)
        {
            GD.PushError($"[Schedules] {ScheduleFile} can't be read, so no hero is about: {e.Message}");
            return;
        }
        foreach (string id in state.Roster.Heroes) EnemySpriteMap.Request(FolderOf(id));
        ReadTalks(state.Roster.Heroes);
    }

    /// <summary>The party is on another map, or the same one was built again. Those who were on it are gone with it.</summary>
    public void Arrive()
    {
        foreach (var round in _here.Values.Where(round => IsInstanceValid(round.Person))) Field.People.SendOff(round.Person);
        _here.Clear();
        _map = _schedules?.Maps.FirstOrDefault(map => map.Value == Field.Floor.ActiveScreen).Key;
        _ground = Field.Party.Walker == null ? null : new RoundsGround(Field);
        (_day, _wait) = (0, FramesToSettle);
    }

    /// <summary>Something was built or taken away on this map.</summary>
    public void ChangeGround()
    {
        _ground?.Forget();
        _wait = FramesToSettle;
        foreach (var round in _here.Values) round.Outdated = true;
    }

    public override void _PhysicsProcess(double delta)
    {
        if (_wait > 0) _wait--;
    }

    public override void _Process(double delta)
    {
        if (_wait > 0 || _schedules is not { } schedules || _map == null || _ground is not { } ground) return;
        if (_day != _state.Clock.Day) PlanDay(schedules);
        double now = _state.Clock.Exact;
        bool runs = now != _shown;
        _shown = now;
        if (_walking != Field.Party.HeroIds) _party = (_walking = Field.Party.HeroIds).Select(id => id.ToString()).ToHashSet();
        var origin = Field.Floor.Screens[Field.Floor.ActiveScreen].GlobalPosition;
        foreach (var (hero, day) in _days)
        {
            var stretch = _party.Contains(hero) ? null : day.At(now);
            if (stretch == null || stretch.Start.Map != _map || stretch.Spot is { Inside: true })
            {
                if (_here.Remove(hero, out var gone) && IsInstanceValid(gone.Person)) Field.People.SendOff(gone.Person);
                continue;
            }
            if (!_here.TryGetValue(hero, out var round))
            {
                _here[hero] = round = new HeroRound(NewPerson(hero, stretch, origin), schedules, ground, origin, hero.Sum(letter => letter));
                round.Person.Lead();
            }
            round.Show(stretch, now, runs, delta, () => _here.Values.Where(other => other != round).Select(other => other.Square).ToHashSet());
        }
    }

    private void PlanDay(HeroSchedules schedules)
    {
        _day = _state.Clock.Day;
        _days.Clear();
        var facts = _state.Buildings.States.ToDictionary(building => building.Key, building => building.Value.Stage);
        foreach (var (id, opening) in schedules.Openings) facts[id] = IsOpen(schedules, opening) ? 1 : 0;
        ScheduleStop[] sick = [new("00:00", schedules.SickSpot)];
        foreach (string hero in _state.Roster.Heroes.Order(StringComparer.Ordinal))
        {
            bool rests = _state.Heroes.Peek(hero).BackOnDay > _day;
            _days[hero] = new HeroDay(schedules, rests ? sick : schedules.StopsOf(hero, _state.Clock.Weekday), facts);
        }
    }

    private bool IsOpen(HeroSchedules schedules, ScheduleOpening opening) =>
        (opening.Spots ?? []).All(row => row.Any(spot => _state.Gathered.IsGone(schedules.Maps.GetValueOrDefault(opening.Map) ?? "", spot, _day)))
        && (opening.Squares is not { } squares || squares.Any(square => !_state.Farm.IsWild(square[0], square[1])));

    private WardPerson NewPerson(string hero, HeroStretch stretch, Vector3 origin)
    {
        var person = PersonScene.Instantiate<WardPerson>();
        person.Name = hero;
        person.PersonId = hero;
        person.Talks = TalksOf(hero);
        person.Definition = EnemySpriteMap.Definition(FolderOf(hero));
        person.Position = new Vector3((float)stretch.Start.X, 0f, (float)stretch.Start.Y);
        Field.People.TakeIn(Field.Floor.ActiveScreen, person);
        return person;
    }

    private string FolderOf(string hero) => Outfits.TryGetValue(hero, out string? folder) ? folder : HeroSpriteMap.FolderFor(hero);
}

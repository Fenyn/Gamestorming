using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.MapGen.Dungeons;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Story;
using Ungilded.Terrain;
using Ungilded.UI;
using Ungilded.World;

namespace Ungilded.Freeplay;

/// <summary>The walked dungeon of a run. The field is on screen while <see cref="FreeplayRun.Current"/> is empty and the
/// expedition menu is shut; a shop, a camp, stairs and a fight take the screen from it and give it back.</summary>
public partial class FreeplayDirector
{
    /// <summary>What a run's dungeon is made from. Without it a run takes the old route map.</summary>
    [Export] public DungeonKit? Dungeon { get; set; }

    /// <summary>The walked field, or null while no dungeon is open.</summary>
    public FieldSegment? Field { get; private set; }

    private DungeonMap? _dungeonMap;
    private DungeonRooms? _rooms;
    private bool _fieldMenu, _opening;
    private string _fieldParty = "";
    private FieldEncounter? _met;

    /// <summary>The secret doors the party has looked for since it came into the room, by link.</summary>
    private readonly HashSet<int> _searched = new();

    /// <summary>Let the party look for the room's secret doors again.</summary>
    public void ForgetSearches() => _searched.Clear();

    /// <summary>Whether the party knows of a secret door on this floor.</summary>
    public bool Noticed(int link) => Session.Run.Dungeon is { } dungeon && (!dungeon.IsHidden(dungeon.Floor, link) || dungeon.IsNoticed(dungeon.Floor, link));

    private bool FieldIsFree => Field is { Blocked: false, Suspended: false, Roamers.PendingFight: null } && !_ui.Visible && LoadingScreen.Current == null;

    /// <summary>The living heroes who walk, the leader first.</summary>
    private List<StringName> Walkers() => Session.Heroes.Where(hero => !hero.Health.IsDead).Select(hero => new StringName(hero.Id)).ToList();

    /// <summary>Give the screen to the field when nothing else needs it. False when the expedition screen stays up.</summary>
    private bool ShowField(FreeplayRun run)
    {
        if (run.Dungeon == null) return false;
        if (run.Current is { Kind: FreeplayNodeKind.Battle or FreeplayNodeKind.Boss } && run.CurrentResolved)
        {
            Session.Continue();
            Save();
        }
        if (run.Current != null || _fieldMenu) return false;
        _ui.Visible = false;
        _ = Walk();
        return true;
    }

    private async Task Walk()
    {
        // The screen can be asked for again while the field still opens.
        if (_opening) return;
        _opening = true;
        bool opens = Field == null;
        try
        {
            if (Field != null && _fieldParty != string.Join(",", Walkers())) CloseField();
            if (Field == null) await OpenField();
            if (Field is not { } field) return;
            if (field.Suspended)
            {
                field.Fade.SetOpaque(true);
                if (_met is { } met) field.Roamers.ClearRoamer(met);
                _met = null;
                await field.ResumeAsync();
                _ = field.Fade.FadeOut(Dungeon!.RevealSeconds);
            }
            ShowFieldHealth();
            field.Held = false;
        }
        catch (Exception e)
        {
            // A dungeon that does not open now would not open the next time either.
            if (opens) Guard(() => GiveUpTrip(e));
            else ShowFault(e);
        }
        finally { _opening = false; }
    }

    private async Task OpenField()
    {
        var dungeon = Session.Run.Dungeon!;
        if (dungeon.Here.Visits == 0) Session.EnterRoom(dungeon.Floor, dungeon.Room, dungeon.Door, Dungeon!);
        Session.DealFinds();
        Session.DealHazards(Dungeon!);
        Save();
        var walkers = Walkers();
        _fieldParty = string.Join(",", walkers);
        _searched.Clear();
        _met = null;
        _rooms = new DungeonRooms(dungeon, Dungeon!) { Party = walkers, HasWounded = Session.Place?.Rescue == null ? null : () => Session.HasWounded };
        _rooms.Entered += OnRoomEntering;
        var field = Dungeon!.FieldScene.Instantiate<FieldSegment>();
        field.MadeRooms = _rooms;
        field.Party.HeroIds = walkers;
        field.StartScreen = DungeonRun.RoomId(dungeon.Floor, dungeon.Room);
        field.StartExit = dungeon.Door;
        field.LeaveOpen = true;
        field.BuildsLater = true;
        for (int f = 0; f < dungeon.Layout.Floors.Length; f++)
            for (int r = 0; r < dungeon.Layout.Floors[f].Rooms.Length; r++)
                foreach (var thing in _rooms.Things(f, r).Where(thing => _rooms.IsUsed(f, r, thing)))
                    field.State.PlayedSpots.Add((DungeonRun.RoomId(f, r), thing.Id));
        field.SpotTriggered += (_, spot, _, _) => Guard(() => UseThing(spot));
        field.SegmentLeft += exit => Guard(() => UseExit(exit[(exit.IndexOf(':') + 1)..]));
        field.RoamerTouched += fight => _ = MeetFoes(fight);
        field.RoomEntered += _ => Guard(AfterRoomEntered);
        AddChild(field);
        Field = field;
        Pickup?.Follow(field);
        Ungilded.Audio.SoundBoard.Instance?.EnterScene("dungeon");
        field.Held = true;
        if (LoadingScreen.Current != null) field.Building.Finish();
        else
        {
            // A run opened with the scene gets here while the tree still sets up its children.
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            await LoadingScreen.Cover(LoadingScene, GetTree(), progress =>
                field.Building.OverFrames(this, LoadingFrameMs, () => progress(BoardShare(field.Building.Ran))));
        }
    }

    private void CloseField()
    {
        _fieldMenu = false;
        CloseFind();
        if (Field is not { } field) return;
        Field = null;
        Pickup?.Follow(null);
        _rooms = null;
        Ungilded.Audio.SoundBoard.Instance?.EnterScene("freeplay");
        RemoveChild(field);
        field.QueueFree();
    }

    private void OnRoomEntering(string room, string exit)
    {
        var (floor, index) = DungeonRun.Parse(room);
        _searched.Clear();
        Session.EnterRoom(floor, index, exit, Dungeon!);
        Save();
    }

    private void AfterRoomEntered()
    {
        ShowFieldHealth();
        if (Session.Run.Defeated) ShowRun();
    }

    private void ShowFieldHealth() => Field?.PartyHp?.SetHeroes(Session.Heroes
        .Select(hero => new HeroHealth(hero.Name, hero.Health.CurrentHP, hero.Health.MaxHP, hero.Health.IsDead)).ToList());

    private void UseThing(string spot)
    {
        if (Field is not { } field || _rooms is not { } rooms) return;
        if (rooms.FindHere(field.Floor.ActiveScreen, spot) is { } find)
        {
            UseFind(find);
            return;
        }
        if (rooms.HazardHere(field.Floor.ActiveScreen, spot) is { } hazard)
        {
            OfferHazard(hazard);
            return;
        }
        if (DungeonRooms.SecretLink(spot) is { } secret)
        {
            _ = OpenSecret(field, secret);
            return;
        }
        var dungeon = Session.Run.Dungeon!;
        var thing = rooms.Things(dungeon.Floor, dungeon.Room).First(t => t.Id == spot);
        switch (thing.Kind)
        {
            case DungeonThing.Camp: UsePlace(FreeplayNodeKind.Camp); return;
            case DungeonThing.Shop: UsePlace(FreeplayNodeKind.Merchant); return;
            case DungeonThing.Retraining: UsePlace(FreeplayNodeKind.Retraining); return;
            case DungeonThing.Wounded:
                string name = Session.TakeWounded();
                Save();
                Callable.From(() =>
                {
                    if (Field != field) return;
                    field.Refresh();
                    field.Say($"{name} joins");
                }).CallDeferred();
                return;
            case DungeonThing.Treasure:
                field.Say(Session.OpenTreasure());
                Ungilded.Audio.SoundBoard.Instance?.Play("chest");
                break;
            case DungeonThing.Key:
                dungeon.TakeKey(dungeon.Floor, thing.Link);
                field.Say("Key");
                Ungilded.Audio.SoundBoard.Instance?.Play("pickup");
                break;
            case DungeonThing.Lever:
                dungeon.Open(dungeon.Floor, thing.Link);
                field.Say("Door open");
                Ungilded.Audio.SoundBoard.Instance?.Play("lever");
                break;
        }
        field.Floor.Screens[field.Floor.ActiveScreen].Spots.GetNode<DungeonSpot>(spot).MarkUsed();
        Save();
    }

    private void UsePlace(FreeplayNodeKind kind)
    {
        Field!.Held = true;
        Session.Use(kind);
        Save();
        ShowRun();
    }

    private void UseExit(string exit)
    {
        Session.Run.Dungeon!.Stairs = exit is DungeonRun.Up or DungeonRun.Down ? exit : "";
        UsePlace(FreeplayNodeKind.Exit);
    }

    /// <summary>The buttons of the stairs the party stands at.</summary>
    private void ShowStairs(DungeonRun dungeon)
    {
        if (dungeon.Stairs == DungeonRun.Down && !dungeon.OnLastFloor) Button(_middle, $"Floor {dungeon.Floor + 2}", () => TakeStairs(1));
        if (dungeon.Stairs == DungeonRun.Up) Button(_middle, $"Floor {dungeon.Floor}", () => TakeStairs(-1));
    }

    private void TakeStairs(int down)
    {
        var dungeon = Session.Run.Dungeon!;
        int floor = dungeon.Floor + down;
        var next = dungeon.Layout.Floors[floor];
        var (room, exit) = down > 0 ? (next.StartRoom, DungeonRun.Up) : (next.BossRoom, DungeonRun.Down);
        Session.Continue();
        if (Field is not { } field)
        {
            Session.EnterRoom(floor, room, exit, Dungeon!);
            Save();
            ShowRun();
            return;
        }
        _ui.Visible = false;
        field.GoTo(DungeonRun.RoomId(floor, room), exit);
        field.Held = false;
    }

    private async Task MeetFoes(FieldEncounter fight)
    {
        if (Field is not { Party.Walker: { } walker } field) return;
        try
        {
            field.Held = true;
            _met = fight;
            var at = GridSpace.WorldToGrid(walker.GlobalPosition);
            var foes = field.Roamers.Standing.FirstOrDefault(roamer => roamer.Fight?.Id == fight.Id);
            Session.Meet(at, foes == null ? at : GridSpace.WorldToGrid(foes.GlobalPosition));
            Save();
            Ungilded.Audio.SoundBoard.Instance?.MeetFight(FightMusic);
            await field.Framing.ContactAsync(fight);
            await field.Fade.FadeIn(Dungeon!.ContactBlackSeconds);
            field.Framing.ReleaseDialogue();
            field.PartyHp?.HideNow();
            await field.SuspendAsync();
            var setup = PrepareFight();
            await _combat!.BuildBoardAhead(setup, LoadingFrameMs);
            if (Field != field) return;
            OpenFight(setup);
            await field.Fade.FadeOut(Dungeon!.RevealSeconds);
        }
        catch (Exception e)
        {
            Ungilded.Audio.SoundBoard.Instance?.LeaveContact();
            if (IsInstanceValid(field)) field.Fade.SetOpaque(false);
            ShowFault(e);
        }
    }

    /// <summary>The setup of the fight the party is in, on the room it stands in.</summary>
    private CombatSetup DungeonFight(DungeonRun dungeon)
    {
        var rooms = new DungeonRooms(dungeon, Dungeon!);
        _fightHazards = (dungeon.Here.Hazards ?? new()).Select(hazard => hazard.Site()).ToList();
        return DungeonFights.Build(DataManager.Instance, Session.Run, rooms.Layout(dungeon.Floor, dungeon.Room), Session.Heroes, Session.FieldMounts())
            with { UsedFinds = rooms.UsedFinds(DungeonRun.RoomId(dungeon.Floor, dungeon.Room)), Hazards = _fightHazards };
    }

    /// <summary>The floor map, a rest and the way back, on the expedition screen.</summary>
    private void ShowDungeonMenu(DungeonRun dungeon)
    {
        _leftColumn.SizeFlagsStretchRatio = Dungeon!.FactsShare;
        _dungeonMap = Dungeon!.MapScene.Instantiate<DungeonMap>();
        _middle.AddChild(_dungeonMap);
        _dungeonMap.Show(dungeon, _rooms ?? new DungeonRooms(dungeon, Dungeon!), Session.HarvestIn);
        Button(_footer, $"Rest · {TravelRestHours} h", () => { Session.Rest(false); Save(); ShowRun(); },
            "Restore HP, spells, focus, and equipment." + (Home != null ? "" : " Threat rises by 1 after every second rest here, or after every fourth at a camp."));
        PrimaryButton("Back", CloseFieldMenu);
    }

    private void ShowDungeonFacts(FreeplayRun run, DungeonRun dungeon)
    {
        CampHeading(_left, Session.Place?.Name ?? dungeon.CurrentFloor.ThemeId.Capitalize());
        int seen = Enumerable.Range(0, dungeon.CurrentFloor.Rooms.Length).Count(room => dungeon.State(dungeon.Floor, room).Seen);
        AddPairs(_left, ("Floor", $"{dungeon.Floor + 1} / {dungeon.Layout.Floors.Length}", ""), ("Rooms seen", $"{seen}", ""));
        if (Home != null) { ShowTripFacts(run); return; }
        const string banked = "Kept when the expedition ends, by return, defeat or abandon.";
        AddPairs(_left, ("Victories", $"{run.Wins}", ""), ("Bosses", $"{run.Bosses}", ""),
            ("Banked roster XP", $"{run.BankedExperience}", banked));
    }

    public void OpenFieldMenu()
    {
        if (!FieldIsFree) return;
        Field!.Held = true;
        _fieldMenu = true;
        ShowRun();
    }

    private void CloseFieldMenu()
    {
        _fieldMenu = false;
        ShowRun();
    }

    public override void _UnhandledInput(InputEvent e)
    {
        if (e.IsActionPressed(InputNames.Map) && CanOpenFloorMap)
        {
            GetViewport().SetInputAsHandled();
            OpenFloorMap();
            return;
        }
        bool menu = e.IsActionPressed(InputNames.PartyMenu);
        if (!menu && !e.IsActionPressed(InputNames.UiCancel)) return;
        if (FieldIsFree && menu) Guard(OpenFieldMenu);
        else if (_fieldMenu && _ui.Visible) Guard(CloseFieldMenu);
        else return;
        GetViewport().SetInputAsHandled();
    }

    public override void _Process(double delta)
    {
        TrackFloorMap(delta);
        ShowSaveNotice();
        OfferFinds();
        if (!FieldIsFree || Field is not { Party.Walker: { } walker } field || Session.Progress.Run?.Dungeon is not { } dungeon) return;
        var at = GridSpace.WorldToGrid(walker.GlobalPosition);
        TendGathering(field);
        LookForFinds(new Vector2(walker.GlobalPosition.X, walker.GlobalPosition.Z));
        WatchHazards(dungeon, walker.GlobalPosition);
        if (!FieldIsFree) return;
        var room = dungeon.CurrentRoom;
        foreach (var door in room.Doors)
        {
            if (door.Link < 0 || !dungeon.IsHidden(dungeon.Floor, door.Link) || dungeon.IsNoticed(dungeon.Floor, door.Link) || _searched.Contains(door.Link)
                || !RoomWalk.Squares(door.Exit, room.Width, room.Height).Any(square => DungeonPlaces.Far(square, at) <= Dungeon!.SecretReach)) continue;
            _searched.Add(door.Link);
            if (!Session.Search(door.Link, Dungeon!.SecretDc + Session.Run.Threat)) continue;
            Save();
            MarkSecrets(field);
            Ungilded.Audio.SoundBoard.Instance?.Play("ui_focus");
            field.Say("Hidden door");
            return;
        }
    }

    /// <summary>Mark the secret doors of the room that the party has noticed.</summary>
    private void MarkSecrets(FieldSegment field)
    {
        var dungeon = Session.Run.Dungeon!;
        foreach (var spot in field.Floor.Screens[field.Floor.ActiveScreen].Spots.GetChildren().OfType<DungeonSpot>())
            if (DungeonRooms.SecretLink(spot.Id) is { } link) spot.LookOnly = !dungeon.IsNoticed(dungeon.Floor, link);
    }

    private async Task OpenSecret(FieldSegment field, int link)
    {
        try
        {
            var dungeon = Session.Run.Dungeon!;
            string exit = DungeonRun.DoorId(Array.FindIndex(dungeon.CurrentRoom.Doors, door => door.Link == link));
            field.Held = true;
            await field.Cutaway.OpenSecret(exit, () => Session.OpenSecret(link));
            if (Field != field) return;
            field.Held = false;
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            Save();
        }
        catch (Exception e)
        {
            if (IsInstanceValid(field)) field.Held = false;
            ShowFault(e);
        }
    }
}

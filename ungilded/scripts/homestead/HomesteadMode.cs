using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Audio;
using Ungilded.Autoload;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;
using Ungilded.Gathering;
using Ungilded.Story;
using Ungilded.UI;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>The homestead mode: runs the clock, ends the days, keeps the save, and sends the party out by the west road.</summary>
public partial class HomesteadMode : Node
{
    [Export(PropertyHint.File, "*.json")] public string DataFile { get; set; } = "";
    [Export(PropertyHint.File, "*.json")] public string TripFile { get; set; } = "";
    [Export(PropertyHint.File, "*.json")] public string BuildingFile { get; set; } = "";
    [Export] public string SaveFile { get; set; } = "";
    [Export] public FieldSegment Field { get; set; } = null!;
    [Export] public FadeOverlay Fade { get; set; } = null!;
    [Export] public FarmPlots Plots { get; set; } = null!;
    [Export] public FarmWild Wild { get; set; } = null!;
    [Export] public FarmHands Hands { get; set; } = null!;
    [Export] public DayLight Light { get; set; } = null!;
    [Export] public BuildingSites Sites { get; set; } = null!;
    [Export] public Hardwoods Woods { get; set; } = null!;
    [Export] public HeroRounds Rounds { get; set; } = null!;

    /// <summary>What can be used on each map.</summary>
    [Export] public HomesteadMap[] Maps { get; set; } = Array.Empty<HomesteadMap>();
    [Export] public HomesteadMap FarmMap { get; set; } = null!;
    [Export] public HomesteadMap CampMap { get; set; } = null!;

    /// <summary>The bed on the ground until a house has beds, and where it lies while its first place is built over.</summary>
    [Export] public FarmPlace Bedroll { get; set; } = null!;
    [Export] public Node3D CampBed { get; set; } = null!;

    /// <summary>The cart that stops on some days.</summary>
    [Export] public PackedScene CartScene { get; set; } = null!;
    [Export] public Node3D CartSpot { get; set; } = null!;
    [Export] public HomesteadHud Hud { get; set; } = null!;

    /// <summary>Where the leader and those with them get up.</summary>
    [Export] public Node3D[] Beds { get; set; } = Array.Empty<Node3D>();

    /// <summary>Where the leader and those with them stand by the camp.</summary>
    [Export] public Node3D[] CampSpots { get; set; } = Array.Empty<Node3D>();

    /// <summary>The end of the camp's west road, in metres of the field. Walking onto it opens the setup screens.</summary>
    [Export] public Rect2 WestRoad { get; set; }
    [Export(PropertyHint.File, "*.tscn")] public string ExpeditionPath { get; set; } = "";
    [Export] public PackedScene LoadingScene { get; set; } = null!;
    [Export] public PackedScene FollowerScene { get; set; } = null!;

    /// <summary>What the ids of the people start with who are part of a map's scene and make way for <see cref="Rounds"/>, before the hero's id.</summary>
    [Export] public string SettlerPrefix { get; set; } = "";

    /// <summary>The ways in the party has come by when a map opens: the farm's lane and the camp's west road.</summary>
    [Export] public string FarmExit { get; set; } = "";
    [Export] public string CampExit { get; set; } = "";

    /// <summary>The camp as it is painted while its bridge is down and once the project that mends it is done.</summary>
    [Export] public PackedScene BrokenCamp { get; set; } = null!;
    [Export] public PackedScene WholeCamp { get; set; } = null!;
    [Export] public string BridgeProject { get; set; } = "";

    [Export] public string CollectSound { get; set; } = "";
    [Export] public float FadeSeconds { get; set; } = 0.8f;
    [Export] public float NightSeconds { get; set; } = 0.6f;
    [Export] public float FellFadeSeconds { get; set; } = 0.25f;
    [Export] public string PathOpenText { get; set; } = "";

    public HomesteadState State => _store.State;

    /// <summary>The party can walk, and nothing is open over the field.</summary>
    public bool IsFree => !_asleep && !_leaving && !Placing.Active && !Field.Blocked && !Field.Talk.Talking && Fade.IsClear && !GetTree().Paused && ModalStack.Instance?.IsOpen != true;

    private (int Day, int Minute) _shown;
    private string _screen = "";
    private HomesteadMap? _map;
    private bool _away;
    private bool _asleep;
    private bool _leaving;
    private bool _bridged;
    private YardArrival _arrival;
    private HomesteadStore _store = null!;
    private BuildingStage? _cart;

    /// <summary>Held while the game runs. Godot 4.6.2 can crash when a scene's C# resources are freed just as the garbage collector gets to them,
    /// and every trip leaves this scene and opens it again.</summary>
    private static PackedScene? _kept;

    /// <summary>The field builds in its own ready call, before this node's, so it learns here who walks.</summary>
    public override void _EnterTree()
    {
        bool again = _store != null;
        _store ??= new(DataFile, TripFile, BuildingFile, SaveFile);
        string player = OwnHeroes.PlayerId(State.Roster);
        HeroSpriteMap.BeginFarmOutfit(this, player);
        if (again) return;
        Field.Party.HeroIds = [new StringName(player)];
        (_arrival, State.Arrival) = (State.Arrival, YardArrival.Camp);
        _introducing = IntroIsDue;
        Field.State = State.World;
        (Field.StartScreen, Field.StartExit) = _arrival == YardArrival.Camp && !_introducing ? (FarmMap.Screen, FarmExit) : (CampMap.Screen, CampExit);
        if (_bridged = BridgeStands) Field.Screens = Field.Screens.Select(scene => scene == BrokenCamp ? WholeCamp : scene).ToArray();
        if (_arrival != YardArrival.Party && !_introducing) return;
        Field.Party.FollowerScene = FollowerScene;
        if (_introducing)
        {
            Field.Party.HeroIds = IntroHeroes.Prepend(player).Select(id => new StringName(id)).ToArray();
            return;
        }
        Field.Party.HeroIds = State.Roster.Party.Where(id => id != player).Prepend(player).Take(FreeplayProgress.PartySize).Select(id => new StringName(id)).ToArray();
    }

    public override void _Ready()
    {
        _kept ??= ResourceLoader.Load<PackedScene>(SceneFilePath);
        if (State.Roster.Own != null) OwnHeroHands.Show(PresetCharacters.BuildFreeplay(State.Roster.PreviewBuild(OwnHero.Id), State.Roster.LevelOf(OwnHero.Id)).Equipment);
        State.DayEnded += _store.Save;
        Plots.Draw(State.Farm);
        Plots.Dress(this);
        Wild.Draw(State.Farm);
        Wild.Taken += Gather;
        Hands.State = State;
        WireDrops();
        Hud.Open(State, _store.Rules.ItemName);
        Hud.Page.CanOpen = () => !Field.Blocked && !Field.Talk.Talking;
        Hud.Toolbar.Picked += Hands.Pick;
        Hands.Worked += () => Hud.Show(State);
        Hands.CanDry += () => Hud.Toolbar.Alert(State.Pack.Place);
        WireEnergy();
        Hands.Asked += Use;
        Hands.Caught += fish => Take(fish, 1);
        Hud.Offers.Changed += Raise;
        foreach (var map in Maps)
            if (map.Spots is { } spots) spots.Taken += Gather;
        WirePlacing();
        Rounds.Open(State);
        Field.SpotTriggered += OnSpot;
        Arrive();
        if (_arrival == YardArrival.Party) Stand(CampSpots);
        else if (_arrival == YardArrival.Camp && !_introducing) Stand(BedSpots);
        Refresh();
        if (State.Roster.Run != null || OwnHeroes.Creating(State.Roster)) GoOut();
        else if (_introducing) OpenIntro();
    }

    public override void _Process(double delta)
    {
        if (Field.Floor.ActiveScreen != _screen) Arrive();
        if (_asleep || _away || _leaving || Field.Blocked) return;
        State.Clock.Tick(delta);
        Refresh();
        if (LoadingScreen.Current == null && (HomesteadStore.TakeNotice() ?? State.TakeNews()) is { } news) Field.Say(news);
        if (State.Clock.DayOver) _ = Sleep(upLate: true);
        else if (Field.Party.Walker is { } leader && WestRoad.HasPoint(new(leader.GlobalPosition.X, leader.GlobalPosition.Z))) GoOut();
    }

    private void Take(string item, int count)
    {
        State.Add(item, count);
        Field.Say($"{_store.Rules.ItemName(item)} +{count}");
    }

    private void Use(FarmPlace place)
    {
        switch (place.Use)
        {
            case FarmPlaceUse.Sleep: _ = Sleep(); break;
            case FarmPlaceUse.Plan: Hud.Offers.Open(Hud.Books.Board); break;
            case FarmPlaceUse.Cook: Hud.Offers.Open(Hud.Books.Kitchen); break;
            case FarmPlaceUse.Trade: Hud.Offers.Open(Hud.Books.Market); break;
            case FarmPlaceUse.Forge: Hud.Offers.Open(Hud.Books.Forge); break;
            case FarmPlaceUse.Gate: Swing(place); break;
            case FarmPlaceUse.Chest: OpenChest(place); break;
            case FarmPlaceUse.Store: OpenStorage(); break;
            case FarmPlaceUse.Fell when State.WhyFull is { } full: Field.Say(full); break;
            case FarmPlaceUse.Fell when HasEnergy(State.Data.Energy.Fell): _ = Fell(place); break;
            case FarmPlaceUse.Collect when State.Collect(place.Project):
                if (CollectSound.Length > 0) SoundBoard.Instance?.Play(CollectSound);
                Sites.ShowWaiting(State.Buildings);
                Pieces.ShowWaiting();
                Hud.Show(State);
                break;
        }
    }

    /// <summary>Cut down a tree over the north path. The screen goes dark while it is cleared away.</summary>
    private async Task Fell(FarmPlace tree)
    {
        Field.Held = true;
        try
        {
            await Woods.Topple(tree);
            await Fade.FadeIn(FellFadeSeconds);
            if (!IsInsideTree()) return;
            bool last = State.Fell(tree.Project);
            Charge(State.Data.Energy.Fell);
            Woods.Clear(State.Felled);
            _store.Save();
            Hud.Show(State);
            await Fade.FadeOut(FellFadeSeconds);
            var woods = State.Buildings.Data.Hardwoods;
            Field.Say($"{_store.Rules.ItemName(woods.Item)} +{woods.Gives}" + (last ? $" · {PathOpenText}" : ""));
        }
        catch (Exception e)
        {
            GD.PushError($"[Homestead] the tree failed: {e}");
            if (IsInstanceValid(this) && IsInsideTree()) Fade.SetOpaque(false);
        }
        finally
        {
            if (IsInstanceValid(this) && IsInsideTree()) Field.Held = false;
        }
    }

    /// <summary>Put the leader and those with them on the spots, in order.</summary>
    private void Stand(Node3D[] spots)
    {
        if (Field.Party.Walker is not { } leader) return;
        leader.Teleport(spots[0].GlobalPosition);
        leader.Face(Vector2.Down);
        foreach (var (follower, spot) in Field.Party.Followers.Zip(spots.Skip(1)))
        {
            follower.Teleport(spot.GlobalPosition);
            follower.Face(Vector2.Down);
        }
        Field.Camera.SnapToFollowTarget();
    }

    /// <summary>Let game minutes pass at once, as an expedition does. Days end on the way.</summary>
    public void Advance(int minutes)
    {
        int day = State.Clock.Day;
        State.Advance(minutes);
        if (State.Clock.Day != day) Wake();
        Refresh();
    }

    /// <summary>The clock stops while another window has the keyboard. A menu stops it by pausing the game.</summary>
    public override void _Notification(int what)
    {
        if (what == NotificationApplicationFocusOut) _away = true;
        if (what == NotificationApplicationFocusIn) _away = false;
    }

    public override void _ExitTree()
    {
        HeroSpriteMap.EndOutfit(this);
        Hands.Finish();
        _store?.Save();
    }

    private async Task Sleep(bool upLate = false)
    {
        if (_asleep) return;
        _asleep = true;
        Field.Held = true;
        try
        {
            await Fade.FadeIn(FadeSeconds);
            if (!IsInsideTree()) return;
            State.EndDay(upLate);
            Wake();
            Refresh();
            await ToSignal(GetTree().CreateTimer(NightSeconds, processAlways: false), SceneTreeTimer.SignalName.Timeout);
            if (!IsInsideTree()) return;
            Field.Held = false;
            _asleep = false;
            await Fade.FadeOut(FadeSeconds);
        }
        catch (Exception e)
        {
            GD.PushError($"[Homestead] the night failed: {e}");
            if (!IsInstanceValid(this) || !IsInsideTree()) return;
            Fade.SetOpaque(false);
            Field.Held = false;
            _asleep = false;
        }
    }

    private void Refresh()
    {
        Light.Show(State.Clock.Exact);
        var now = (State.Clock.Day, State.Clock.Minute);
        if (now == _shown) return;
        _shown = now;
        Sites.ShowMinute(State.Clock.Minute);
        Pieces.Dark = Sites.Dark;
        ShowCart();
        Hud.Show(State);
    }
}

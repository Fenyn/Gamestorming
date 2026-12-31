using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Audio;
using Ungilded.Fishing;
using Ungilded.Gathering;
using Ungilded.UI;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>The leader's work on the farm: takes a slot of the toolbar in hand, outlines the square aimed at, and uses
/// the held item there. The interact key also works the nearest place, whatever is in hand.</summary>
public partial class FarmHands : Node3D
{
    [Export] public FieldSegment Field { get; set; } = null!;

    /// <summary>Metres in front of the leader at which a spot is looked for on a map without squares to work.</summary>
    [Export] public float Reach { get; set; } = 0.7f;

    /// <summary>Metres between that point and a spot that gives a material, at the most.</summary>
    [Export] public float SpotReach { get; set; } = 0.75f;

    [Export] public float FlashSeconds { get; set; } = 1f;

    /// <summary>The outline where the held item works, and where it does nothing.</summary>
    [Export] public Color WorksTint { get; set; } = Colors.White;
    [Export] public Color IdleTint { get; set; } = Colors.Gray;
    [Export] public Godot.Collections.Dictionary<FarmAction, string> Sounds { get; set; } = new();
    [Export] public string FillSound { get; set; } = "";
    [Export] public string EatSound { get; set; } = "";
    [Export] public string FullText { get; set; } = "";

    /// <summary>The state changed under the leader's hands.</summary>
    public event Action? Worked;

    /// <summary>The can in hand is empty.</summary>
    public event Action? CanDry;

    /// <summary>The key was pressed at a place that is not the well.</summary>
    public event Action<FarmPlace>? Asked;

    /// <summary>A fish came in on the rod, by its item id.</summary>
    public event Action<string>? Caught;

    /// <summary>Asked before the rod is drawn back. False leaves it as it is.</summary>
    public Func<bool> MayCast { get; set; } = () => true;

    /// <summary>The lure was thrown.</summary>
    public event Action? Cast;

    /// <summary>Where the key works on the map the party is on.</summary>
    public IReadOnlyList<FarmPlace> Places { get; private set; } = Array.Empty<FarmPlace>();

    /// <summary>The spots of the map the party is on that give materials.</summary>
    public IReadOnlyList<GatherSpot> Spots { get; private set; } = Array.Empty<GatherSpot>();

    /// <summary>The farm's own ground, or null while the party is on another map.</summary>
    public Node3D? Ground { get; private set; }

    public HomesteadState State { get; set; } = null!;

    private InteractCue _cue = null!;
    private MeshInstance3D _outline = null!;
    private ShaderMaterial _line = null!;
    private Node3D _spot = null!;
    private FarmPlace? _place;
    private Node3D? _over;
    private (int X, int Y)? _square;
    private GatherSpot? _thing;
    private Angler _angler = null!;
    private CastSpot? _water;

    /// <summary>The key talks to someone now, in place of any work.</summary>
    private bool _person;
    private static readonly StringName Tint = "tint";

    /// <summary>Seconds between two looks at what the key works on across the map.</summary>
    [Export] public float MarkSeconds { get; set; } = 0.2f;

    private double _markWait;

    /// <summary>What the player reads when the storage takes no more, or null.</summary>
    public Func<string?> WhyFull { get; set; } = () => null;

    private bool Free => Field.Party.Walker is { Frozen: false } && !Field.Blocked && !Field.Talk.Talking;

    public override void _Ready()
    {
        _cue = GetNode<InteractCue>("%Cue");
        _outline = GetNode<MeshInstance3D>("%Outline");
        _line = (ShaderMaterial)_outline.GetSurfaceOverrideMaterial(0);
        _spot = GetNode<Node3D>("%Spot");
        _aim = GetNode<FarmAim>("%Aim");
        _angler = GetNode<Angler>("%Angler");
        _angler.Caught += Land;
        _angler.Lost += LoseLure;
        _angler.Thrown += () => Cast?.Invoke();
        _angler.Count = item => State.Count(item);
        Field.Interactions.HostGoesFirst = GoesFirst;
        _cue.Placing += () =>
        {
            if (Named is ({ } over, var height) && IsInstanceValid(over) && GetViewport().GetCamera3D() is { } camera) _cue.PlaceAt(camera.UnprojectPosition(over.GlobalPosition + Vector3.Up * height));
        };
    }

    public override void _Process(double delta)
    {
        bool free = Free;
        _aim.Tick((float)delta, Field.Party.Walker?.IsMoving == true);
        Swing((float)delta, free);
        _angler.Step((float)delta, free, Field, State.Clock.Minute);
        KeepOverSoil();
        _cue.Quiet = !free || _angler.Out;
        Mark(delta, free && !_angler.Out);
        if (free && !_angler.Out) Look(Field.Party.Walker!);
        _outline.Visible = free && !_angler.Out && IsMarked;
        if (!free) return;
        if (Devices.InputDevice.InteractPressed) Take(FarmPress.Key);
        GoOn();
    }

    /// <summary>The mark shows what a press works on. What the cue already lights and names needs none.</summary>
    private bool IsMarked => (_person || _place != null) && !HeldWorks ? false
        : _thing != null ? _thing.Data.WorkedWith.Count > 0 || _over != _thing : _water != null || _square != null;

    public override void _UnhandledInput(InputEvent e)
    {
        // The wheel with Ctrl is the camera's.
        if (!Free || e is InputEventMouseButton { CtrlPressed: true }) return;
        int place = InputNames.FarmSlots.FindIndex(slot => e.IsActionPressed(slot));
        if (place >= 0) Pick(place);
        else if (e.IsActionPressed(InputNames.FarmSlotPrev)) Turn(-1);
        else if (e.IsActionPressed(InputNames.FarmSlotNext)) Turn(1);
        else if (e.IsActionPressed(InputNames.FarmRow) && _angler.Out) Turn(1);
        else if (e.IsActionPressed(InputNames.FarmRow)) Change(pack => pack.NextRow());
        else if (e.IsActionPressed(InputNames.FarmUse)) Click(e is InputEventMouseButton);
        else return;
        GetViewport().SetInputAsHandled();
    }

    /// <summary>Take on the places of the map and its buildings. Call it with none before a building goes.</summary>
    public void SetPlaces(IReadOnlyList<FarmPlace> places)
    {
        Places = places;
        _place = null;
        _cue.Dismiss();
    }

    /// <summary>Take on the spots of the map the party came to, and its ground if it is the farm's.</summary>
    public void SetMap(IReadOnlyList<GatherSpot> spots, Node3D? ground)
    {
        Finish();
        _angler.PullIn();
        (Spots, Ground) = (spots, ground);
        (_thing, _square, _water, _over) = (null, null, null, null);
        _aim.Forget();
        _cue.Dismiss();
    }

    /// <summary>Take the slot of the toolbar in hand.</summary>
    public void Pick(int place) => Change(pack => pack.Pick(place));

    /// <summary>The slot before or after, or the lure while the rod is drawn back.</summary>
    private void Turn(int by)
    {
        if (_angler.Aims) _angler.Change(by);
        else if (!_angler.Out) Change(pack => pack.Step(by));
    }

    /// <summary>The bar changes at once. A swing under way keeps the tool it began with.</summary>
    private void Change(Action<Backpack> how)
    {
        _angler.PullIn();
        how(State.Pack);
        Worked?.Invoke();
    }

    /// <summary>Pick the place or the square in reach.</summary>
    private void Look(PartyWalker leader)
    {
        var at = leader.GlobalPosition;
        var place = Places.Where(p => !p.Shut && p.IsVisibleInTree() && Flat(p.GlobalPosition).DistanceTo(Flat(at)) <= p.Reach).MinBy(p => Flat(p.GlobalPosition).DistanceTo(Flat(at)));
        Target(leader);
        _place = place;
        _person = Field.Interactions.KeyTarget() is StorySpot { Kind: StorySpotKind.Talk };
        if (_thing != null) Outline(_thing.GlobalPosition with { Y = at.Y }, _thing.Data.Works(State.Pack.Held));
        else if (_water is { } water) Outline(water.Square, works: true);
        else if (_square is (int x, int y)) Outline(Ground!.ToGlobal(new Vector3(x + 0.5f, 0f, y + 0.5f)) with { Y = at.Y }, State.ActionAt(x, y) != FarmAction.None);
        Node3D? over = _person ? null : place != null ? place : _thing is { Data.WorkedWith.Count: 0 } ? _thing : null;
        if (_cue.Flashing && (over ?? _thing) == _over) return;
        if (over == null) _cue.Dismiss();
        else if (!_cue.Showing || over != _over) _cue.ShowKey(over, place?.Things ?? _thing!.Things, place?.Verb ?? _thing!.Data.Verb);
        _over = over ?? _thing;
    }

    /// <summary>Mark from afar what the bare key works on: the places, and what is picked by hand. Trees and rocks take a tool, so they get none.</summary>
    private void Mark(double delta, bool shown)
    {
        _markWait -= delta;
        if (shown && _markWait > 0) return;
        _markWait = shown ? MarkSeconds : 0;
        _cue.Mark(!shown ? Array.Empty<CueMark>() : Places.Where(place => IsInstanceValid(place) && !place.Shut && place.IsVisibleInTree() && (place.Needs.Length == 0 || State.Count(place.Needs) > 0))
            .Select(place => new CueMark(place, place.Things, PointsOver(place, place.Things, place.WordHeight)))
            .Concat(Spots.Where(spot => IsInstanceValid(spot) && spot.IsOpen && spot.Data.WorkedWith.Count == 0)
                .Select(spot => new CueMark(spot, spot.Things, PointsOver(spot, spot.Things, spot.WordHeight)))).ToArray());
    }

    private static Vector3[] PointsOver(Node3D over, IReadOnlyList<GeometryInstance3D> things, float height) =>
        things.Count > 0 ? CueMark.Corners(things) : new[] { over.GlobalPosition + Vector3.Up * height };

    /// <summary>What the words stand over, and how many metres over it.</summary>
    private (Node3D? Over, float Height) Named => _place != null ? (_place, _place.WordHeight) : (_thing, _thing?.WordHeight ?? 0f);

    private void Outline(Vector3 at, bool works)
    {
        _spot.GlobalPosition = at;
        _line.SetShaderParameter(Tint, works ? WorksTint : IdleTint);
    }

    private void UsePlace(FarmPlace place)
    {
        if (place.Needs.Length > 0 && State.Count(place.Needs) == 0) _cue.Flash(place.NeedsText, FlashSeconds);
        else if (place.Use == FarmPlaceUse.FillCan) Fill();
        else Asked?.Invoke(place);
    }

    /// <summary>A press of the use button or the mouse. It aims first, so the swing goes where the click was.</summary>
    private void Click(bool mouse)
    {
        if (mouse) _aim.UsePointer();
        if (!_angler.Out) Look(Field.Party.Walker!);
        Take(FarmPress.Use);
    }

    /// <summary>A person or an object in reach comes before the work for the key, and only before idle hands for the use button.</summary>
    private void Act(FarmPress press)
    {
        if (_angler.Out) _angler.Press();
        else if (press == FarmPress.Use)
        {
            if (HeldWorks) UseHeld();
            else if (!_person && _place == null && !Eat()) UseHeld();
        }
        else if (_person) return;
        else if (_place != null) UsePlace(_place);
        else if (Field.Interactions.KeyTarget() == null) UseHeld();
    }

    /// <summary>Eat one of what is in hand. False when it is no food or the leader is not hungry.</summary>
    private bool Eat()
    {
        if (State.Pack.Held is not { } held || !State.Eat(held)) return false;
        _toEnd = BareSeconds;
        Play(EatSound);
        Worked?.Invoke();
        return true;
    }

    /// <summary>Use the held item on what is marked.</summary>
    private void UseHeld()
    {
        _repeats = FarmAction.None;
        string? held = State.Pack.Held;
        if (GivesGoods && WhyFull() is { } full) Field.Say(full);
        else if (_thing != null) Strike(_thing, held);
        else if (_water is { } water)
        {
            if (MayCast()) _angler.Begin(Field, Field.Party.Walker!, water, held!);
        }
        else if (_square is (int x, int y)) WorkSquare(x, y, held);
    }

    /// <summary>The held item would bring something home.</summary>
    private bool GivesGoods => _thing != null ? _thing.Data.Works(State.Pack.Held) : _water != null || _square is (int x, int y) && State.ActionAt(x, y) == FarmAction.Harvest;

    private void Strike(GatherSpot spot, string? tool)
    {
        if (!spot.Data.Works(tool))
        {
            if (spot.Data.Needs.Length > 0) _cue.Flash(spot.Data.Needs, FlashSeconds);
            return;
        }
        bool bare = spot.Data.WorkedWith.Count == 0;
        Begin(bare ? FarmWork.Pick : ToolWorks[tool!], FarmAction.Clear, spot.Data.Id, bare ? null : tool, () => Blow(spot, tool));
    }

    private bool Blow(GatherSpot spot, string? tool)
    {
        var blow = IsInstanceValid(spot) ? spot.Strike(tool) : GatherBlow.None;
        if (blow == GatherBlow.Taken) Worked?.Invoke();
        return blow is GatherBlow.Hit or GatherBlow.Taken;
    }

    private void WorkSquare(int x, int y, string? held)
    {
        var action = State.ActionAt(x, y);
        if (State.CanWork(x, y)) Begin(SquareWorks[action], action, State.Farm.At(x, y)?.Crop, null, () => Do(x, y, held, action));
        else if (action == FarmAction.Water) CanDry?.Invoke();
    }

    private void Land(FishData fish, int length)
    {
        bool best = State.KeepBest(fish.Id, length);
        Caught?.Invoke(fish.Id);
        Field.Say($"{fish.Name} · {length} cm" + (best ? " · Best" : ""));
        Worked?.Invoke();
    }

    private void LoseLure(LureData lure)
    {
        if (!lure.Endless) State.Add(lure.Id, -1);
        Field.Say($"{lure.Name} lost");
        Worked?.Invoke();
    }

    private bool Do(int x, int y, string? held, FarmAction action)
    {
        if (!State.Work(x, y, held)) return false;
        Play(Sounds.GetValueOrDefault(action, ""));
        Worked?.Invoke();
        return true;
    }

    private void Fill()
    {
        if (State.Water == State.Data.CanSquares)
        {
            _cue.Flash(FullText, FlashSeconds);
            return;
        }
        State.FillCan();
        Play(FillSound);
        Worked?.Invoke();
    }

    private static void Play(string sound)
    {
        if (sound.Length > 0) SoundBoard.Instance?.Play(sound);
    }

    private static Vector2 Flat(Vector3 at) => new(at.X, at.Z);
}

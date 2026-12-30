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

/// <summary>The leader's work on the farm: takes a slot of the toolbar in hand, outlines the square in front, and uses
/// the held item there. The interact key also works the nearest place, whatever is in hand.</summary>
public partial class FarmHands : Node3D
{
    [Export] public FieldSegment Field { get; set; } = null!;

    /// <summary>Metres in front of the leader at which the square is picked.</summary>
    [Export] public float Reach { get; set; } = 0.7f;

    /// <summary>Metres between that point and a spot that gives a material, at the most.</summary>
    [Export] public float SpotReach { get; set; } = 0.75f;

    [Export] public float FlashSeconds { get; set; } = 1f;

    /// <summary>The outline where the held item works, and where it does nothing.</summary>
    [Export] public Color WorksTint { get; set; } = Colors.White;
    [Export] public Color IdleTint { get; set; } = Colors.Gray;
    [Export] public Godot.Collections.Dictionary<FarmAction, string> Sounds { get; set; } = new();
    [Export] public string FillSound { get; set; } = "";
    [Export] public string FullText { get; set; } = "";

    /// <summary>The state changed under the leader's hands.</summary>
    public event Action? Worked;

    /// <summary>The can in hand is empty.</summary>
    public event Action? CanDry;

    /// <summary>The key was pressed at a place that is not the well.</summary>
    public event Action<FarmPlace>? Asked;

    /// <summary>A fish came in on the rod, by its item id.</summary>
    public event Action<string>? Caught;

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
    private static readonly StringName Tint = "tint";

    /// <summary>Seconds between two looks at what the key works on across the map.</summary>
    [Export] public float MarkSeconds { get; set; } = 0.2f;

    private double _markWait;

    private bool Free => Field.Walker is { Frozen: false } && !Field.Blocked && !Field.Talking;

    public override void _Ready()
    {
        _cue = GetNode<InteractCue>("%Cue");
        _outline = GetNode<MeshInstance3D>("%Outline");
        _line = (ShaderMaterial)_outline.GetSurfaceOverrideMaterial(0);
        _spot = GetNode<Node3D>("%Spot");
        _angler = GetNode<Angler>("%Angler");
        _angler.Caught += Land;
        _angler.Lost += LoseLure;
        _angler.Count = item => State.Count(item);
        _cue.Placing += () =>
        {
            if (Aimed is ({ } over, var height) && IsInstanceValid(over) && GetViewport().GetCamera3D() is { } camera) _cue.PlaceAt(camera.UnprojectPosition(over.GlobalPosition + Vector3.Up * height));
        };
    }

    public override void _Process(double delta)
    {
        bool free = Free;
        Swing((float)delta, free);
        _angler.Step((float)delta, free, Field, State.Clock.Minute);
        KeepOverSoil();
        _cue.Quiet = !free || _angler.Out;
        Mark(delta, free && !_angler.Out);
        if (free && !_angler.Out) Look(Field.Walker!);
        _outline.Visible = free && !_angler.Out && _place == null && (_thing is { Data.WorkedWith.Count: > 0 } || _thing == null && (_water != null || _square != null));
        // A person or an object in reach of the key comes before the square.
        if (free) Repeat();
        if (!free || !Devices.InputDevice.InteractPressed) return;
        if (_place != null) UsePlace(_place);
        else if (Field.CueOver == null) UseHeld();
    }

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
        else if (e.IsActionPressed(InputNames.FarmUse)) UseHeld();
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

    private void Change(Action<Backpack> how)
    {
        Finish();
        _angler.PullIn();
        how(State.Pack);
        Worked?.Invoke();
    }

    /// <summary>Pick the place or the square in reach.</summary>
    private void Look(PartyWalker leader)
    {
        var at = leader.GlobalPosition;
        var place = Places.Where(p => !p.Shut && p.IsVisibleInTree() && Flat(p.GlobalPosition).DistanceTo(Flat(at)) <= p.Reach).MinBy(p => Flat(p.GlobalPosition).DistanceTo(Flat(at)));
        var ahead = Flat(at) + leader.Facing * Reach;
        _thing = place == null ? NearestSpot(ahead) : null;
        _water = place == null && _thing == null ? _angler.Aim(Field, State.Pack.Held) : null;
        _square = _thing == null && _water == null ? SquareAt(ahead) : null;
        if (_thing != null) Outline(_thing.GlobalPosition with { Y = at.Y }, _thing.Data.Works(State.Pack.Held));
        else if (_water is { } water) Outline(water.Square, works: true);
        else if (_square is (int x, int y)) Outline(Ground!.ToGlobal(new Vector3(x + 0.5f, 0f, y + 0.5f)) with { Y = at.Y }, State.ActionAt(x, y) != FarmAction.None);
        Node3D? over = place != null ? place : _thing is { Data.WorkedWith.Count: 0 } ? _thing : null;
        if (_cue.Flashing && (over ?? _thing) == _over) return;
        if (over == null) _cue.Dismiss();
        else if (!_cue.Showing || over != _over) _cue.ShowKey(over, place?.Things ?? _thing!.Things, place?.Verb ?? _thing!.Data.Verb);
        (_place, _over) = (place, over ?? _thing);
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
    private (Node3D? Over, float Height) Aimed => _place != null ? (_place, _place.WordHeight) : (_thing, _thing?.WordHeight ?? 0f);

    private void Outline(Vector3 at, bool works)
    {
        _spot.GlobalPosition = at;
        _line.SetShaderParameter(Tint, works ? WorksTint : IdleTint);
    }

    /// <summary>The square of the farm there, when it is one that can be worked: open ground, a tilled square or water.</summary>
    private (int X, int Y)? SquareAt(Vector2 at)
    {
        if (Ground == null) return null;
        var here = Ground.ToLocal(new Vector3(at.X, 0f, at.Y));
        var (x, y) = (Mathf.FloorToInt(here.X), Mathf.FloorToInt(here.Z));
        return State.Farm.At(x, y) != null || State.ActionAt(x, y) != FarmAction.None ? (x, y) : null;
    }

    private GatherSpot? NearestSpot(Vector2 ahead)
    {
        GatherSpot? nearest = null;
        float best = SpotReach;
        foreach (var spot in Spots)
            if (spot.IsOpen && spot.Foot.DistanceTo(ahead) is var far && far <= best) (nearest, best) = (spot, far);
        return nearest;
    }

    private void UsePlace(FarmPlace place)
    {
        if (place.Needs.Length > 0 && State.Count(place.Needs) == 0) _cue.Flash(place.NeedsText, FlashSeconds);
        else if (place.Use == FarmPlaceUse.FillCan) Fill();
        else Asked?.Invoke(place);
    }

    /// <summary>Use the held item on the spot or the square in front.</summary>
    private void UseHeld()
    {
        if (_angler.Out)
        {
            _angler.Press();
            return;
        }
        if (_place != null) return;
        if (IsTooFull())
        {
            Finish();
            _repeats = FarmAction.None;
            Field.Say(State.WhyFull!);
            return;
        }
        if (_thing != null) Strike(_thing);
        if (_water is { } water)
        {
            Finish();
            (_clip, _repeats) = ("", FarmAction.None);
            _angler.Begin(Field, Field.Walker!, water, State.Pack.Held!);
            return;
        }
        if (_square is not (int x, int y)) return;
        Finish();
        var action = State.ActionAt(x, y);
        _repeats = action;
        if (!State.CanWork(x, y) || !Begin(action, State.Farm.At(x, y)?.Crop, () => Do(x, y))) Do(x, y);
    }

    /// <summary>The held item would bring something home, and the storage can't take it.</summary>
    private bool IsTooFull() => State.StorageIsFull && (_thing != null ? _thing.Data.Works(State.Pack.Held) : _water != null || _square is (int x, int y) && State.ActionAt(x, y) == FarmAction.Harvest);

    private void Strike(GatherSpot spot)
    {
        Finish();
        string? tool = State.Pack.Held;
        if (!spot.Data.Works(tool))
        {
            _repeats = FarmAction.None;
            if (spot.Data.Needs.Length > 0) _cue.Flash(spot.Data.Needs, FlashSeconds);
            return;
        }
        (_repeats, _struck, _rest) = (FarmAction.Clear, spot, BlowSeconds);
        if (!Begin(FarmAction.Clear, spot.Data.Id, () => Blow(spot, tool), spot.Data.WorkedWith.Count > 0 ? tool : null)) Blow(spot, tool);
    }

    private void Blow(GatherSpot spot, string? tool)
    {
        if (IsInstanceValid(spot) && spot.Strike(tool) == GatherBlow.Taken) Worked?.Invoke();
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

    private void Do(int x, int y)
    {
        var action = State.ActionAt(x, y);
        if (State.Work(x, y))
        {
            Play(Sounds.GetValueOrDefault(action, ""));
            Worked?.Invoke();
        }
        else if (action == FarmAction.Water) CanDry?.Invoke();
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

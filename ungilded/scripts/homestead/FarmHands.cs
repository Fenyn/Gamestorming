using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Audio;
using Ungilded.UI;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>The leader's work on the farm: takes a slot of the toolbar in hand, outlines the square in front, and uses
/// the held item there. The interact key also works the nearest place, whatever is in hand.</summary>
public partial class FarmHands : Node3D
{
    [Export] public FieldSegment Field { get; set; } = null!;
    [Export] public FarmPlace[] Places { get; set; } = Array.Empty<FarmPlace>();

    /// <summary>Metres in front of the leader at which the square is picked.</summary>
    [Export] public float Reach { get; set; } = 0.7f;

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

    /// <summary>Places that came with a building.</summary>
    public IReadOnlyList<FarmPlace> BuiltPlaces { get; private set; } = Array.Empty<FarmPlace>();

    public HomesteadState State { get; set; } = null!;

    private InteractCue _cue = null!;
    private MeshInstance3D _outline = null!;
    private ShaderMaterial _line = null!;
    private Node3D _spot = null!;
    private FarmPlace? _place;
    private FarmSquare? _square;
    private static readonly StringName Tint = "tint";

    private bool Free => Field.Walker is { Frozen: false } && !Field.Blocked && !Field.Talking;

    public override void _Ready()
    {
        _cue = GetNode<InteractCue>("%Cue");
        _outline = GetNode<MeshInstance3D>("%Outline");
        _line = (ShaderMaterial)_outline.GetSurfaceOverrideMaterial(0);
        _spot = GetNode<Node3D>("%Spot");
        _cue.Placing += () =>
        {
            if (_place != null && GetViewport().GetCamera3D() is { } camera) _cue.PlaceAt(camera.UnprojectPosition(_place!.GlobalPosition + Vector3.Up * _place.WordHeight));
        };
    }

    public override void _Process(double delta)
    {
        bool free = Free;
        _cue.Quiet = !free;
        if (free) Look(Field.Walker!);
        _outline.Visible = free && _square != null && _place == null;
        // A person or an object in reach of the key comes before the square.
        if (!free || !Input.IsActionJustPressed(InputNames.Interact)) return;
        if (_place != null) UsePlace(_place);
        else if (Field.CueOver == null) UseHeld();
    }

    public override void _UnhandledInput(InputEvent e)
    {
        // The wheel with Ctrl is the camera's.
        if (!Free || e is InputEventMouseButton { CtrlPressed: true }) return;
        int place = InputNames.FarmSlots.FindIndex(slot => e.IsActionPressed(slot));
        if (place >= 0) Pick(place);
        else if (e.IsActionPressed(InputNames.FarmSlotPrev)) Change(pack => pack.Step(-1));
        else if (e.IsActionPressed(InputNames.FarmSlotNext)) Change(pack => pack.Step(1));
        else if (e.IsActionPressed(InputNames.FarmRow)) Change(pack => pack.NextRow());
        else if (e.IsActionPressed(InputNames.FarmUse)) UseHeld();
        else return;
        GetViewport().SetInputAsHandled();
    }

    /// <summary>Take on the places of the buildings that stand now. Call it with none before a building goes.</summary>
    public void SetBuilt(IReadOnlyList<FarmPlace> places)
    {
        BuiltPlaces = places;
        _place = null;
        _cue.Dismiss();
    }

    /// <summary>Take the slot of the toolbar in hand.</summary>
    public void Pick(int place) => Change(pack => pack.Pick(place));

    private void Change(Action<Backpack> how)
    {
        how(State.Pack);
        Worked?.Invoke();
    }

    /// <summary>Pick the place or the square in reach.</summary>
    private void Look(PartyWalker leader)
    {
        var at = leader.GlobalPosition;
        var place = Places.Concat(BuiltPlaces).Where(p => !p.Shut && p.IsVisibleInTree() && Flat(p.GlobalPosition).DistanceTo(Flat(at)) <= p.Reach).MinBy(p => Flat(p.GlobalPosition).DistanceTo(Flat(at)));
        var ahead = Flat(at) + leader.Facing * Reach;
        _square = State.Farm.At(Mathf.FloorToInt(ahead.X), Mathf.FloorToInt(ahead.Y));
        if (_square != null)
        {
            _spot.GlobalPosition = new Vector3(_square.X + 0.5f, at.Y, _square.Y + 0.5f);
            _line.SetShaderParameter(Tint, State.ActionAt(_square) == FarmAction.None ? IdleTint : WorksTint);
        }
        if (_cue.Flashing && place == _place) return;
        if (place == null) _cue.Dismiss();
        else if (!_cue.Showing || place != _place) _cue.ShowKey(place, place.Things, place.Verb);
        _place = place;
    }

    private void UsePlace(FarmPlace place)
    {
        if (place.Needs.Length > 0 && State.Count(place.Needs) == 0) _cue.Flash(place.NeedsText, FlashSeconds);
        else if (place.Use == FarmPlaceUse.FillCan) Fill();
        else Asked?.Invoke(place);
    }

    /// <summary>Use the held item on the square in front.</summary>
    private void UseHeld()
    {
        if (_square == null || _place != null) return;
        var action = State.ActionAt(_square);
        if (State.Work(_square))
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

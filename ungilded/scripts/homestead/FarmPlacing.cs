using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Audio;
using Ungilded.UI;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>Putting things on the farm. The party stands still while a square goes over the ground, by the mouse or by the walk keys,
/// and the camera goes with it. With something in hand its ghost lies there; with an empty hand the key takes up what is there.</summary>
public partial class FarmPlacing : Node3D
{
    [Export] public FieldSegment Field { get; set; } = null!;
    [Export] public FarmPieces Pieces { get; set; } = null!;

    /// <summary>The squares under the ghost that are free, those that are not, and the thing the key would take up.</summary>
    [Export] public MultiMeshInstance3D FreeSquares { get; set; } = null!;
    [Export] public MultiMeshInstance3D BarredSquares { get; set; } = null!;
    [Export] public MultiMeshInstance3D MarkedSquares { get; set; } = null!;

    /// <summary>What the camera follows.</summary>
    [Export] public Node3D Eye { get; set; } = null!;

    /// <summary>How see-through the ghost is.</summary>
    [Export] public float GhostTransparency { get; set; } = 0.35f;

    [Export] public string PlaceSound { get; set; } = "";
    [Export] public string TakeSound { get; set; } = "";

    [Export] public string PlaceCaption { get; set; } = "";
    [Export] public string TurnCaption { get; set; } = "";
    [Export] public string MoveCaption { get; set; } = "";
    [Export] public string TakeCaption { get; set; } = "";
    [Export] public string BackCaption { get; set; } = "";
    [Export] public string DoneCaption { get; set; } = "";

    /// <summary>What is in hand or what the keys do changed.</summary>
    public event Action? Shown;
    public event Action? Ended;

    public bool Active { get; private set; }

    /// <summary>What is in hand, or null.</summary>
    public PlaceableData? Kind { get; private set; }

    /// <summary>True when what is in hand stands on the farm already, so it costs nothing.</summary>
    public bool Moving => _moving != null;

    public IReadOnlyList<(StringName Action, string Caption)> Hints { get; private set; } = [];

    private HomesteadState _state = null!;
    private PlacedThing? _moving;
    private BuildingStage? _ghost;
    private readonly Dictionary<StandardMaterial3D, StandardMaterial3D> _faded = new();
    private (int X, int Y) _square;
    private int _turn;

    private FarmLayout Layout => _state.Farm.Layout;
    private PlacedThing? Under => Kind == null ? Layout.At(_square.X, _square.Y) : null;

    /// <summary>The north-west square of what is in hand.</summary>
    private (int X, int Y) Corner
    {
        get
        {
            var (wide, deep) = FarmLayout.SizeOf(Kind!, _turn);
            return (_square.X - wide / 2, _square.Y - deep / 2);
        }
    }

    public override void _Ready() => Visible = false;

    /// <param name="kind">What to put down first, or null to start with an empty hand.</param>
    /// <param name="at">Where on the farm to start, in metres of the world.</param>
    public void Begin(HomesteadState state, PlaceableData? kind, Vector3 at)
    {
        (_state, Active, Visible, _byMouse, _down) = (state, true, true, false, false);
        Field.Held = true;
        var here = ToLocal(at);
        _square = Clamped(Mathf.FloorToInt(here.X), Mathf.FloorToInt(here.Z));
        (_turn, Eye.Position) = (0, MiddleOf(_square));
        Field.Camera.Follow(Eye, Field.Camera.Yaw);
        Hold(kind);
    }

    public void End()
    {
        if (!Active) return;
        Drop();
        (Active, Visible) = (false, false);
        if (Field.Party.Walker is { } leader) Field.Camera.Follow(leader, Field.Camera.Yaw);
        Field.Held = false;
        Ended?.Invoke();
    }

    /// <summary>The keys and a click on their hints.</summary>
    public void Press(StringName action)
    {
        if (action == InputNames.Interact) Act();
        else if (action == InputNames.FarmTurn) TurnOrTake();
        else if (action == InputNames.UiCancel) Back();
    }

    private void GoTo(int x, int y)
    {
        var to = Clamped(x, y);
        if (to == _square) return;
        _square = to;
        Refresh();
        // A row of fence or path goes down while the key stays down.
        if (_down && Kind is { Project: false, Wide: 1, Deep: 1, Slots: 0 } && !Moving) Act();
    }

    private (int X, int Y) Clamped(int x, int y)
    {
        var (wide, deep) = _state.Farm.Size;
        return (Math.Clamp(x, 0, wide - 1), Math.Clamp(y, 0, deep - 1));
    }

    /// <summary>Where the leader and those with them stand.</summary>
    public IEnumerable<Vector3> Feet => Field.Party.Followers.Select(one => one.GlobalPosition).Append(Field.Party.Walker!.GlobalPosition);

    private static Vector3 MiddleOf((int X, int Y) square) => new(square.X + 0.5f, 0f, square.Y + 0.5f);

    private void Act()
    {
        if (Kind == null)
        {
            if (Under is { } thing) PickUp(thing);
            return;
        }
        var (x, y) = Corner;
        if (!FarmLayout.SquaresOf(Kind, x, y, _turn).All(IsFree)) return;
        if (_moving is { } moved)
        {
            if (!Layout.Move(moved, x, y, _turn)) return;
            Play(PlaceSound);
            Hold(null);
            return;
        }
        if (!_state.Place(Kind, x, y, _turn)) return;
        Play(PlaceSound);
        if (_state.CanPlace(Kind)) Refresh();
        else Hold(null);
    }

    private void PickUp(PlacedThing thing)
    {
        var kind = Layout.KindOf(thing);
        var (wide, deep) = FarmLayout.SizeOf(kind, thing.Turn);
        (_moving, Pieces.Lifted, _turn, _down) = (thing, thing, thing.Turn, false);
        // With the mouse the hand stays where it is, or the ghost would jump at the next move.
        if (!_byMouse)
        {
            _square = (thing.X + wide / 2, thing.Y + deep / 2);
            Eye.Position = MiddleOf(_square);
        }
        Play(TakeSound);
        Hold(kind);
    }

    private void TurnOrTake()
    {
        if (Kind is { Turns: true }) _turn = (_turn + 1) % 4;
        else if (Under is { } thing && _state.Take(thing)) Play(TakeSound);
        Refresh();
    }

    /// <summary>Put a moved thing back, or stop.</summary>
    private void Back()
    {
        if (Moving) Hold(null);
        else End();
    }

    private void Drop()
    {
        (Kind, _moving, Pieces.Lifted) = (null, null, null);
        _ghost?.QueueFree();
        _ghost = null;
    }

    private void Hold(PlaceableData? kind)
    {
        var moving = kind == null ? null : _moving;
        Drop();
        (Kind, _moving, Pieces.Lifted) = (kind, moving, moving);
        if (kind != null)
        {
            AddChild(_ghost = Pieces.Ghost(kind));
            foreach (var part in _ghost.FindChildren("*", nameof(GeometryInstance3D), true, false).OfType<GeometryInstance3D>())
                Fade(part);
        }
        Refresh();
    }

    /// <summary>Make a part of the ghost see-through. A material cut out by its alpha has no half tones, so it gets a copy that has.</summary>
    private void Fade(GeometryInstance3D part)
    {
        (part.Transparency, part.CastShadow) = (GhostTransparency, GeometryInstance3D.ShadowCastingSetting.Off);
        if (part is not MeshInstance3D { Mesh: { } mesh } model) return;
        for (int i = 0; i < mesh.GetSurfaceCount(); i++)
        {
            if (mesh.SurfaceGetMaterial(i) is not StandardMaterial3D solid) continue;
            if (!_faded.TryGetValue(solid, out var faded))
            {
                _faded[solid] = faded = (StandardMaterial3D)solid.Duplicate();
                faded.Transparency = BaseMaterial3D.TransparencyEnum.AlphaDepthPrePass;
            }
            model.SetSurfaceOverrideMaterial(i, faded);
        }
    }

    private bool IsFree((int X, int Y) square)
    {
        if (!Layout.IsFree(square.X, square.Y, _moving)) return false;
        return Kind!.Flat || !Feet.Any(foot => ToLocal(foot) is var at && (Mathf.FloorToInt(at.X), Mathf.FloorToInt(at.Z)) == square);
    }

    private void Refresh()
    {
        var hints = new List<(StringName, string)>();
        if (Kind != null)
        {
            var (x, y) = Corner;
            var squares = FarmLayout.SquaresOf(Kind, x, y, _turn).ToLookup(IsFree);
            Lay(FreeSquares, squares[true]);
            Lay(BarredSquares, squares[false]);
            Lay(MarkedSquares, []);
            FarmPieces.Stand(_ghost!, Kind, x, y, _turn);
            Pieces.JoinGhost(_ghost!, Kind, x, y);
            hints.Add((InputNames.Interact, PlaceCaption));
            if (Kind.Turns) hints.Add((InputNames.FarmTurn, TurnCaption));
            hints.Add((InputNames.UiCancel, Moving ? BackCaption : DoneCaption));
        }
        else
        {
            Lay(FreeSquares, []);
            Lay(BarredSquares, []);
            Lay(MarkedSquares, Under is { } thing ? FarmLayout.SquaresOf(Layout.KindOf(thing), thing.X, thing.Y, thing.Turn) : [_square]);
            if (Under != null) hints.Add((InputNames.Interact, MoveCaption));
            if (Under is { } there && _state.CanTake(there)) hints.Add((InputNames.FarmTurn, TakeCaption));
            hints.Add((InputNames.UiCancel, DoneCaption));
        }
        Hints = hints;
        Shown?.Invoke();
    }

    private static void Lay(MultiMeshInstance3D tiles, IEnumerable<(int X, int Y)> squares)
    {
        int count = 0;
        foreach (var square in squares.Take(tiles.Multimesh.InstanceCount)) tiles.Multimesh.SetInstanceTransform(count++, new Transform3D(Basis.Identity, MiddleOf(square)));
        tiles.Multimesh.VisibleInstanceCount = count;
    }

    private static void Play(string sound)
    {
        if (sound.Length > 0) SoundBoard.Instance?.Play(sound);
    }
}

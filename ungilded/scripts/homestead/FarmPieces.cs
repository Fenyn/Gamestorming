using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>Stands what the player put on the farm on its squares, in the map's own metres.</summary>
public partial class FarmPieces : Node3D
{
    [Export] public PieceLook[] Looks { get; set; } = Array.Empty<PieceLook>();

    /// <summary>Some pieces are about to go, and after that the new ones stand.</summary>
    public event Action? Changing;
    public event Action? Changed;

    /// <summary>The last change put up or took away something that opens round whoever stands behind it.</summary>
    public bool RoofsChanged { get; private set; }

    private static readonly (int X, int Y)[] Ways = [(0, -1), (1, 0), (0, 1), (-1, 0)];

    /// <summary>All that decides how a piece looks.</summary>
    private readonly record struct Look(PackedScene Scene, int X, int Y, int Turn, bool Open, int Joined);

    private readonly Dictionary<PlacedThing, (Look Look, BuildingStage Stage)> _drawn = new();
    private HomesteadState _state = null!;
    private PlacedThing? _hidden;
    private bool _dark;

    private FarmLayout Layout => _state.Farm.Layout;

    public IEnumerable<FarmPlace> Places => _drawn.Values.SelectMany(d => d.Stage.Places);

    public bool Dark
    {
        set
        {
            _dark = value;
            foreach (var (_, stage) in _drawn.Values) stage.Dark = value;
        }
    }

    /// <summary>The thing that is in the player's hand, which does not stand on its squares meanwhile.</summary>
    public PlacedThing? Lifted
    {
        set
        {
            _hidden = value;
            foreach (var (thing, (_, stage)) in _drawn) stage.Visible = thing != value;
        }
    }

    public void Draw(HomesteadState state)
    {
        _state = state;
        Layout.Changed += Redraw;
        Redraw();
    }

    public override void _ExitTree()
    {
        if (_state != null) Layout.Changed -= Redraw;
    }

    /// <summary>Which thing the place belongs to.</summary>
    public PlacedThing? ThingOf(FarmPlace place) => _drawn.FirstOrDefault(d => d.Value.Stage.IsAncestorOf(place)).Key;

    /// <summary>Put up what is new or looks different now, and take away the rest.</summary>
    public void Redraw()
    {
        var now = Layout.Things.ToDictionary(thing => thing, LookOf);
        var gone = _drawn.Where(d => !now.TryGetValue(d.Key, out var look) || look != d.Value.Look).Select(d => d.Key).ToList();
        if (gone.Count > 0) Changing?.Invoke();
        RoofsChanged = gone.Any(thing => Roofs(_drawn[thing].Stage).Any());
        foreach (var thing in gone)
        {
            RemoveChild(_drawn[thing].Stage);
            _drawn[thing].Stage.QueueFree();
            _drawn.Remove(thing);
        }
        foreach (var (thing, look) in now)
        {
            if (_drawn.ContainsKey(thing)) continue;
            var stage = Make(look.Scene, Layout.KindOf(thing), look.X, look.Y, look.Turn);
            if (stage is FarmPiece piece)
            {
                piece.Open = look.Open;
                for (int side = 0; side < Ways.Length; side++) piece.Join(side, (look.Joined & 1 << side) != 0);
            }
            stage.Dark = _dark;
            stage.Visible = thing != _hidden;
            AddChild(stage);
            RoofsChanged |= Roofs(stage).Any();
            _drawn[thing] = (look, stage);
        }
        ShowWaiting();
        Changed?.Invoke();
    }

    public void ShowWaiting()
    {
        foreach (var (thing, (_, stage)) in _drawn)
            if (Layout.KindOf(thing).Project) stage.ShowWaiting(_state.Buildings[thing.Id].Waiting);
    }

    /// <summary>A copy to hold over the ground, as it would look on the square. It is not added to a scene yet.</summary>
    public BuildingStage Ghost(PlaceableData kind)
    {
        var ghost = SceneOf(kind, 0, 0).Instantiate<BuildingStage>();
        ghost.ProcessMode = ProcessModeEnum.Disabled;
        ghost.Dark = false;
        ghost.ShowWaiting(0);
        foreach (var part in Roofs(ghost)) part.RemoveFromGroup(FieldOverhead.OverheadPartGroup);
        if (ghost is FarmPiece piece)
        {
            piece.Open = false;
            for (int side = 0; side < Ways.Length; side++) piece.Join(side, false);
        }
        return ghost;
    }

    /// <summary>Show how a ghost of a fence on the square would meet what stands beside it.</summary>
    public void JoinGhost(BuildingStage ghost, PlaceableData kind, int x, int y)
    {
        if (ghost is not FarmPiece piece || !kind.Draws) return;
        for (int side = 0; side < Ways.Length; side++) piece.Join(side, Layout.Joins(x, y, Ways[side].X, Ways[side].Y));
    }

    private static IEnumerable<Node> Roofs(BuildingStage stage) => stage.GetChildren().Where(part => part.IsInGroup(FieldOverhead.OverheadPartGroup));

    /// <summary>Stand a scene on squares, turned.</summary>
    public static void Stand(Node3D stage, PlaceableData kind, int x, int y, int turn)
    {
        var (wide, deep) = FarmLayout.SizeOf(kind, turn);
        stage.Position = new Vector3(x + wide / 2f, 0f, y + deep / 2f);
        stage.RotationDegrees = Vector3.Up * (-90f * turn);
    }

    private static BuildingStage Make(PackedScene scene, PlaceableData kind, int x, int y, int turn)
    {
        var stage = scene.Instantiate<BuildingStage>();
        Stand(stage, kind, x, y, turn);
        return stage;
    }

    private Look LookOf(PlacedThing thing)
    {
        var kind = Layout.KindOf(thing);
        int joined = 0;
        if (kind.Draws)
            for (int side = 0; side < Ways.Length; side++)
                if (Layout.Joins(thing.X, thing.Y, Ways[side].X, Ways[side].Y)) joined |= 1 << side;
        var scene = kind.Project && _state.Buildings[kind.Id].Stage == 0 && LookFor(kind).Works is { } works ? works : SceneOf(kind, thing.X, thing.Y);
        return new(scene, thing.X, thing.Y, thing.Turn, thing.Open, joined);
    }

    private PieceLook LookFor(PlaceableData kind) => Looks.First(look => look.Kind == kind.Id);

    private PackedScene SceneOf(PlaceableData kind, int x, int y)
    {
        var scenes = LookFor(kind).Scenes;
        return scenes[(x * 7 + y * 11) % scenes.Length];
    }
}

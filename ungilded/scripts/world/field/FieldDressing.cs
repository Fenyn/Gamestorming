using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>What stands on the maps of a <see cref="FieldSegment"/> besides their tiles, and what it does under the open sky
/// (<see cref="OpenAir"/>): the party walks off the end of a road into the next field, and the trees between the camera and the
/// party fade.</summary>
public partial class FieldDressing : Node
{
    private FieldInputs _inputs = null!;
    private BuiltFloor _floor = null!;
    private FieldParty _party = null!;

    internal void Wire(FieldInputs inputs, BuiltFloor floor, FieldParty party)
    {
        _inputs = inputs;
        _floor = floor;
        _party = party;
    }

    private TerrainStage Stage => _inputs.Stage;
    private OrbitCameraRig Camera => _inputs.Camera;
    private Node3D RoomLayer => _inputs.RoomLayer;
    private IMadeRooms? MadeRooms => _inputs.MadeRooms;

    /// <summary>Maps whose blank tiles are holes to look down into. On any other map they fill with wall.</summary>
    [Export] public string[] OpenDrops { get; set; } = Array.Empty<string>();

    /// <summary>Tiles along the edge, centred on the exit, that lead down a road.</summary>
    [Export] public int RoadExitTiles { get; set; } = 5;

    /// <summary>Metres round the party, and up, that no tree may hide.</summary>
    [Export] public float ClearViewMetres { get; set; } = 3f;

    [Export] public float ClearViewHeight { get; set; } = 2f;

    /// <summary>Metres the party walks before the trees are looked at again.</summary>
    [Export] public float ClearViewStep { get; set; } = 0.25f;

    /// <summary>What stands on a map besides its tiles, by screen id: models with their colliders, in the map's own metres.</summary>
    [Export] public Godot.Collections.Dictionary<string, PackedScene> Landmarks { get; set; } = new();

    /// <summary>A second list like <see cref="Landmarks"/>, for props and small life. No script writes these scenes.
    /// Its solid props stop roamers as well as the party (FieldDressing.Details.cs).</summary>
    [Export] public Godot.Collections.Dictionary<string, PackedScene> Details { get; set; } = new();

    /// <summary>The landmark scene and the details of a map, those it has.</summary>
    private IEnumerable<PackedScene> StandsOn(string screen)
    {
        foreach (var list in new[] { Landmarks, Details })
            if (list.TryGetValue(screen, out var scene) && scene != null) yield return scene;
    }

    /// <summary>The part of a map a scene is acted on, by screen id, in the map's own tiles: no grass grows there to hide
    /// anyone.</summary>
    [Export] public Godot.Collections.Dictionary<string, Rect2I> BareGround { get; set; } = new();

    internal HashSet<Vector2I> BareTiles() => BareGround.Where(pair => _floor.Plan.Screens.ContainsKey(pair.Key))
        .SelectMany(pair => Enumerable.Range(pair.Value.Position.Y, pair.Value.Size.Y)
            .SelectMany(y => Enumerable.Range(pair.Value.Position.X, pair.Value.Size.X).Select(x => _floor.Plan.Global(pair.Key, new PF2eVec(x, y)))))
        .Concat(BarePatchTiles()).Select(_floor.Plan.Merged).Select(t => new Vector2I(t.x, t.y)).ToHashSet();

    /// <summary>A landmark scene of a map stands, by the map's screen id.</summary>
    internal event Action<string, FieldLandmark>? LandmarkPlaced;

    private Vector3 _viewKept = Vector3.Inf;

    /// <summary>Look at the trees again even if the party has not moved.</summary>
    internal void LookAgain() => _viewKept = Vector3.Inf;

    /// <summary>True for an exit at the edge of an open field that leads to another one.</summary>
    internal bool IsRoad(string screen, ScreenExit exit)
    {
        var def = _floor.Plan.Screens[screen];
        return MadeRooms == null && OpenAir.Is(def.BiomeId) && !exit.LeavesField && exit.Door.Length == 0 && def.Exits.Any(e => e.Id == exit.Id && SegmentLayout.EdgeStep(def, e.Tile) != null);
    }

    /// <summary>Widen the exit's area to the whole road.</summary>
    internal void SpanRoad(string screen, ScreenExit exit)
    {
        var def = _floor.Plan.Screens[screen];
        var step = SegmentLayout.EdgeStep(def, def.Exits.First(e => e.Id == exit.Id).Tile) ?? new PF2eVec(0, 0);
        if (exit.GetChildren().OfType<CollisionShape3D>().FirstOrDefault() is not { } area) return;
        area.Shape = new BoxShape3D { Size = step.x != 0 ? new Vector3(1f, 1f, RoadExitTiles) : new Vector3(RoadExitTiles, 1f, 1f) };
    }

    internal void PlaceLandmarks()
    {

        _solid.Clear();
        foreach (var (id, screen) in _floor.Screens)
        {
            foreach (var scene in StandsOn(id))
            {
                var landmark = scene.Instantiate<Node3D>();
                screen.AddChild(landmark);
                if (landmark is FieldLandmark told) LandmarkPlaced?.Invoke(id, told);
                if (Details.TryGetValue(id, out var details) && details == scene) BlockTiles(id, landmark);
            }
        }
    }

    internal void KeepPartyInView()
    {
        if (_party.Leader == null || !OpenAir.Is(_floor.Biome())) return;
        var round = new Vector3(ClearViewMetres, 0f, ClearViewMetres);
        Camera.KeepSharp = new Aabb(_party.Leader.GlobalPosition - round, round * 2f);
        Stage.SetTreeFigures(_party.Figures());
        if (Stage.KeepRoundInView(_party.Leader.GlobalPosition, ClearViewMetres) || _viewKept.DistanceTo(_party.Leader.GlobalPosition) < ClearViewStep) return;
        _viewKept = _party.Leader.GlobalPosition;
        var half = new Vector3(ClearViewMetres, 0f, ClearViewMetres);
        Stage.KeepInView(new Aabb(_viewKept - half, half * 2f + Vector3.Up * ClearViewHeight));
    }
}

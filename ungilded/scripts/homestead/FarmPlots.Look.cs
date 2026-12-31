using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Props;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>The farm in a <see cref="FarmLook"/>: beds, grounds, things to clear and tidied scenery.</summary>
public partial class FarmPlots
{
    private HomesteadMode _mode = null!;
    private FarmSheet? _sheet;
    private Node3D? _flowerbeds;
    private bool _worksChanged = true;
    private (string? Held, Vector2I Square) _lined;

    /// <summary>Lay the grounds, before the farm is drawn.</summary>
    public void Dress(HomesteadMode mode)
    {
        _mode = mode;
        AddChild(_sheet = Look.Sheet.Instantiate<FarmSheet>());
    }

    public override void _Process(double delta)
    {
        if (_sheet == null || _mode.Field.Party.Walker is not { } leader) return;
        var at = ToLocal(leader.GlobalPosition);
        string? held = _mode.IsFree && _mode.State.HoldsFarmTool ? _mode.State.Pack.Held : null;
        var now = (held, new Vector2I(Mathf.FloorToInt(at.X), Mathf.FloorToInt(at.Z)));
        if (now != _lined || _worksChanged)
        {
            _sheet.ShowLines(held == null ? null : (x, y) => !_farm.IsWater(x, y) && _mode.State.ActionAt(x, y) is FarmAction.Till or FarmAction.Sow or FarmAction.Water, at);
            (_lined, _worksChanged) = (now, false);
        }
        else if (held != null) _sheet.Follow(at);
    }

    private void OnGrew(int x, int y, string kind) => _worksChanged = true;

    private void JoinRound(FarmSquare square)
    {
        foreach (var (x, y) in FarmBeds.Round8)
            if (_farm.At(square.X + x, square.Y + y) is { } near && _drawn.TryGetValue((near.X, near.Y), out var place))
                ((MeshInstance3D)place.GetChild(0)).Mesh = Look.Beds.Of(IsTilled, near.X, near.Y);
    }

    private bool IsTilled(int x, int y) => _farm.At(x, y) != null;

    private void LayBed(Node3D place, FarmSquare square)
    {
        var bed = Lay(place, Look.Beds.Of(IsTilled, square.X, square.Y), Vector3.Zero);
        bed.MaterialOverride = square.Wet ? Look.Beds.Wet : Look.Beds.Dry;
    }

    /// <summary>Draw the grounds of the map that was just built, and put its scenery in order.</summary>
    private void Tidy(FieldSegment map, IEnumerable<Node3D> parts)
    {
        var layout = map.World.PlanOf(map.Floor.ActiveScreen).Screens[map.Floor.ActiveScreen].Layout;
        bool Earth(int x, int y) => x >= 0 && y >= 0 && x < layout.Width && y < layout.Height && layout.GetSurface(x, y) == PF2e.MapGen.SurfaceType.Dirt;
        bool Road(int x, int y) => Earth(x, y) && _farm.IsShut(x, y);
        _sheet!.Open(new(_farm.Size.Wide, _farm.Size.Deep), Earth, _farm.IsShut);
        var plants = LoosePlants(parts).Select(plant => new FarmPlant(ModelOf(plant.Mesh), ToLocal(plant.GlobalPosition), size => Resize(plant, size))).Concat(ScatteredPlants(map));
        Look.Tidy.Apply(plants, (x, y) => !_farm.IsWater(x, y) && (Road(x, y) || !_farm.IsShut(x, y)), (x, y) => _farm.IsWater(x, y) || _farm.IsShut(x, y) && !Road(x, y));
        _flowerbeds?.Free();
        AddChild(_flowerbeds = new Node3D());
        foreach (var (mesh, stands) in Look.Tidy.Flowerbeds())
        {
            var flower = new MeshInstance3D { Mesh = mesh, Transform = stands };
            _flowerbeds.AddChild(flower);
            CoverOf(flower.GlobalPosition).Add(flower.Hide);
        }
    }

    private static string ModelOf(Mesh mesh) => mesh.ResourcePath.GetFile();

    private static void Resize(MeshInstance3D plant, float size)
    {
        if (size > 0f) plant.Scale *= size;
        else plant.Hide();
    }

    private IEnumerable<FarmPlant> ScatteredPlants(Node map)
    {
        foreach (var patch in Scatters(map).SelectMany(scatter => scatter.Models).Concat(PlantedFlowers(map)))
            for (int i = 0; i < patch.Multimesh.InstanceCount; i++)
            {
                int index = i;
                var stands = patch.Multimesh.GetInstanceTransform(i);
                yield return new(ModelOf(patch.Multimesh.Mesh), ToLocal(patch.GlobalTransform * stands.Origin),
                    size => patch.Multimesh.SetInstanceTransform(index, new Transform3D(stands.Basis.Scaled(Vector3.One * Mathf.Max(size, 0.001f)), stands.Origin)));
            }
    }

    /// <summary>The flowers the open-air dressing puts on the map's flower squares.</summary>
    private static IEnumerable<MultiMeshInstance3D> PlantedFlowers(Node node) => node is OpenAirDressing
        ? node.GetChildren().SelectMany(props => props.GetChildren()).OfType<MultiMeshInstance3D>()
        : node.GetChildren().SelectMany(PlantedFlowers);
}

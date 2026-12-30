using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Terrain;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>Draws the tilled squares of the farm, in the map's own metres: the beds and the crops.</summary>
public partial class FarmPlots : Node3D
{
    private static readonly StringName Sway = "sway";

    [Export] public CropLook[] Crops { get; set; } = Array.Empty<CropLook>();

    /// <summary>What the names of the loose stones on the map start with. Those on a tilled square go, as the plants do.</summary>
    [Export] public string[] Loose { get; set; } = Array.Empty<string>();

    /// <summary>One look for every kind of square.</summary>
    [Export] public FarmLook Look { get; set; } = null!;

    /// <summary>Metres the foot of a crop is over the map's floor.</summary>
    [Export] public float SoilHeight { get; set; } = 0.02f;

    /// <summary>How far a plant may stand from the square's middle, metres, and how much its size may differ.</summary>
    [Export] public float Stray { get; set; } = 0.05f;
    [Export] public float SizeSpread { get; set; } = 0.1f;

    /// <summary>Degrees a plant may be turned out of its row.</summary>
    [Export] public float Turn { get; set; } = 10f;

    private readonly Dictionary<(int, int), Node3D> _drawn = new();
    private readonly Dictionary<(int, int), List<Action>> _cover = new();
    private Farm _farm = null!;

    public void Draw(Farm farm)
    {
        _farm = farm;
        farm.Changed += Redraw;
        farm.Layout.Changed += BareLayout;
        farm.Grew += OnGrew;
        foreach (var square in farm.Tilled) Redraw(square);
    }

    public override void _ExitTree()
    {
        if (_farm == null) return;
        _farm.Changed -= Redraw;
        _farm.Layout.Changed -= BareLayout;
        _farm.Grew -= OnGrew;
    }

    /// <summary>Learn what grows on the map that was just built, and take it off the tilled squares.</summary>
    public void TakeOver(FieldSegment map, IEnumerable<Node3D> parts)
    {
        _cover.Clear();
        Tidy(map, parts);
        foreach (var plant in LoosePlants(parts)) CoverOf(plant.GlobalPosition).Add(plant.Hide);
        foreach (var patch in Scatters(map).SelectMany(scatter => scatter.Models))
            for (int i = 0; i < patch.Multimesh.InstanceCount; i++)
            {
                int index = i;
                var stands = patch.Multimesh.GetInstanceTransform(i);
                CoverOf(patch.GlobalTransform * stands.Origin).Add(() => patch.Multimesh.SetInstanceTransform(index, new Transform3D(Basis.FromScale(Vector3.One * 0.001f), stands.Origin)));
            }
        foreach (var square in _farm.Tilled) Bare(square.X, square.Y);
        BareLayout();
    }

    private void BareLayout()
    {
        _worksChanged = true;
        foreach (var (x, y) in _farm.Layout.Squares) Bare(x, y);
    }

    /// <summary>The map is about to go.</summary>
    public void LetGo() => _cover.Clear();

    private IEnumerable<MeshInstance3D> LoosePlants(IEnumerable<Node3D> parts) => parts.SelectMany(part => part.GetChildren()).OfType<MeshInstance3D>().Where(thing => IsLoose(thing) || Look.Tidy.IsGone(ModelOf(thing.Mesh)));

    private bool IsLoose(MeshInstance3D thing)
    {
        if (thing.GetInstanceShaderParameter(Sway).VariantType != Variant.Type.Nil) return true;
        string name = thing.Name;
        return Loose.Any(start => name.StartsWith(start, StringComparison.Ordinal));
    }

    private static IEnumerable<DecorScatter> Scatters(Node node)
    {
        if (node is DecorScatter scatter) yield return scatter;
        else
            for (int i = 0; i < node.GetChildCount(); i++)
                foreach (var found in Scatters(node.GetChild(i))) yield return found;
    }

    private List<Action> CoverOf(Vector3 at)
    {
        var here = ToLocal(at);
        var square = (Mathf.FloorToInt(here.X), Mathf.FloorToInt(here.Z));
        if (!_cover.TryGetValue(square, out var cover)) _cover[square] = cover = new();
        return cover;
    }

    private void Bare(int x, int y)
    {
        if (!_cover.Remove((x, y), out var cover)) return;
        foreach (var hide in cover) hide();
    }

    private void Redraw(FarmSquare square)
    {
        _worksChanged = true;
        if (!_drawn.ContainsKey((square.X, square.Y))) JoinRound(square);
        Bare(square.X, square.Y);
        if (_drawn.Remove((square.X, square.Y), out var old)) old.QueueFree();
        var place = new Node3D { Position = new Vector3(square.X + 0.5f, 0f, square.Y + 0.5f) };
        var chance = new Random(square.X * 7919 + square.Y * 104729);
        AddChild(place);
        _drawn[(square.X, square.Y)] = place;
        LayBed(place, square);
        if (Crops.FirstOrDefault(c => c.Crop == square.Crop) is not { } look) return;
        float Off() => (chance.NextSingle() * 2f - 1f) * Stray;
        int step = _farm.StepOf(square);
        var plant = Lay(place, look.Steps[step - 1], new Vector3(Off(), SoilHeight, Off()));
        plant.RotationDegrees = Vector3.Up * (chance.Next(2) * 180f + (chance.NextSingle() - 0.5f) * Turn);
        plant.Scale = Vector3.One * (1f + (chance.NextSingle() * 2f - 1f) * SizeSpread) * Look.StepSizes[step - 1];
        plant.SetInstanceShaderParameter(Sway, look.Sway);
    }

    private static MeshInstance3D Lay(Node3D place, Mesh mesh, Vector3 at)
    {
        var made = new MeshInstance3D { Mesh = mesh, Position = at };
        place.AddChild(made);
        return made;
    }
}
